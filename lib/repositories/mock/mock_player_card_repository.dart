// PROTOTYPE ONLY: Local mock player cards using shared_preferences. Real Riot /
// Steam / OpenDota lookups will be proxied by ASP.NET Core (Phase 2).

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/app_exception.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../../models/player_card.dart';
import '../auth_repository.dart';
import '../player_card_repository.dart';
import 'mock_seed_data.dart';

class MockPlayerCardRepository implements PlayerCardRepository {
  MockPlayerCardRepository(this.auth);

  final AuthRepository auth;

  static const String cardsKey = 'braketly_mock_player_cards_v1';
  static const Duration _refreshDelay = Duration(milliseconds: 400);

  // ---------------------------------------------------------------------------
  // PlayerCardRepository
  // ---------------------------------------------------------------------------

  @override
  Future<List<PlayerCard>> searchPlayers({
    required GameProvider provider,
    String query = '',
  }) async {
    final session = await auth.getCurrentSession();
    final cards = await _loadCards();
    return _filter(cards, provider, query)
        .map((c) => _overlay(c, session))
        .toList();
  }

  @override
  Future<PlayerCard?> searchPlayer({
    required GameProvider provider,
    required String query,
  }) async {
    if (query.trim().isEmpty) return null;
    final matches = await searchPlayers(provider: provider, query: query);
    return _bestMatch(matches, query);
  }

  @override
  Future<PlayerCard?> getLinkedCard(String userId) async {
    final session = await auth.getCurrentSession();
    final cards = await _loadCards();
    final card = cards.where((c) => c.userId == userId).firstOrNull;
    return card == null ? null : _overlay(card, session);
  }

  @override
  Future<PlayerCard> linkAndRefresh({
    required GameProvider provider,
    required String query,
  }) async {
    final session = await _requireSession();
    if (query.trim().isEmpty) {
      throw const AppException('Enter a game tag to link.');
    }

    final cards = await _loadCards();
    final match = _bestMatch(_filter(cards, provider, query), query);
    if (match == null) {
      throw const AppException('No matching player found for that game tag.');
    }
    if (match.userId != null && match.userId != session.userId) {
      throw const AppException(
        'This game account is already linked to another Braketly user.',
      );
    }

    final now = DateTime.now();
    late PlayerCard linked;
    final updated = <PlayerCard>[];
    for (final c in cards) {
      if (c.id == match.id) {
        linked = _rebuild(
          c,
          userId: session.userId,
          age: session.age,
          country: session.country,
          lastSyncedAt: now,
        );
        updated.add(linked);
      } else if (c.userId == session.userId) {
        // Clear the user's previously linked card.
        updated.add(_rebuild(c, userId: null, age: c.age, country: c.country));
      } else {
        updated.add(c);
      }
    }
    await _saveCards(updated);
    return linked;
  }

  @override
  Future<void> unlinkCard() async {
    final session = await _requireSession();
    final cards = await _loadCards();
    if (!cards.any((c) => c.userId == session.userId)) return;
    final updated = [
      for (final c in cards)
        c.userId == session.userId
            ? _rebuild(c, userId: null, age: c.age, country: c.country)
            : c,
    ];
    await _saveCards(updated);
  }

  @override
  Future<PlayerCard> refreshCard(String playerCardId) async {
    await Future<void>.delayed(_refreshDelay);
    final cards = await _loadCards();
    final index = cards.indexWhere((c) => c.id == playerCardId);
    if (index == -1) throw const AppException('Player card not found.');

    cards[index] = cards[index].copyWith(lastSyncedAt: DateTime.now());
    await _saveCards(cards);
    final session = await auth.getCurrentSession();
    return _overlay(cards[index], session);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<AuthSession> _requireSession() async {
    final session = await auth.getCurrentSession();
    if (session == null) {
      throw const AppException('No active session. Please log in again.');
    }
    return session;
  }

  List<PlayerCard> _filter(
    List<PlayerCard> cards,
    GameProvider provider,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    final byProvider = cards.where((c) => c.provider == provider);
    if (q.isEmpty) return byProvider.toList();
    return byProvider
        .where(
          (c) =>
              c.inGameTag.toLowerCase().contains(q) ||
              c.displayName.toLowerCase().contains(q) ||
              c.rankLabel.toLowerCase().contains(q),
        )
        .toList();
  }

  /// Prefers an exact (case-insensitive) tag/name match, else the first match.
  PlayerCard? _bestMatch(List<PlayerCard> matches, String query) {
    if (matches.isEmpty) return null;
    final q = query.trim().toLowerCase();
    for (final c in matches) {
      if (c.inGameTag.toLowerCase() == q || c.displayName.toLowerCase() == q) {
        return c;
      }
    }
    return matches.first;
  }

  /// Shows the session's latest age/country (including null) on its own card.
  PlayerCard _overlay(PlayerCard card, AuthSession? session) {
    if (session == null || card.userId != session.userId) return card;
    return _rebuild(
      card,
      userId: card.userId,
      age: session.age,
      country: session.country,
    );
  }

  /// Like copyWith, but can set nullable fields back to null.
  PlayerCard _rebuild(
    PlayerCard c, {
    required String? userId,
    required int? age,
    required String? country,
    DateTime? lastSyncedAt,
  }) {
    return PlayerCard(
      id: c.id,
      userId: userId,
      displayName: c.displayName,
      provider: c.provider,
      providerAccountId: c.providerAccountId,
      inGameTag: c.inGameTag,
      avatarUrl: c.avatarUrl,
      rankLabel: c.rankLabel,
      wins: c.wins,
      losses: c.losses,
      isVacBanned: c.isVacBanned,
      age: age,
      country: country,
      lastSyncedAt: lastSyncedAt ?? c.lastSyncedAt,
    );
  }

  /// Loads cards, seeding when storage is empty or corrupted.
  Future<List<PlayerCard>> _loadCards() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(cardsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final cards = <PlayerCard>[];
          for (final item in decoded) {
            if (item is! Map<String, dynamic>) continue;
            try {
              cards.add(PlayerCard.fromJson(item));
            } catch (_) {
              // Skip a single malformed card.
            }
          }
          if (cards.isNotEmpty) return cards;
        }
      } catch (_) {
        // Fall through and reseed.
      }
    }
    final seeded = MockSeedData.playerCards();
    await _saveCards(seeded);
    return seeded;
  }

  Future<void> _saveCards(List<PlayerCard> cards) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      cardsKey,
      jsonEncode(cards.map((c) => c.toJson()).toList()),
    );
  }
}
