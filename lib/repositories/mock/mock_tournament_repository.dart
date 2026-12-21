// PROTOTYPE ONLY: Local mock tournaments & registrations using
// shared_preferences. Real persistence will live in ASP.NET Core (Phase 2).

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../models/auth_session.dart';
import '../../models/check_in_result.dart';
import '../../models/enums.dart';
import '../../models/registration.dart';
import '../../models/tournament.dart';
import '../auth_repository.dart';
import '../tournament_repository.dart';
import 'mock_seed_data.dart';

class MockTournamentRepository implements TournamentRepository {
  MockTournamentRepository(this.auth);

  final AuthRepository auth;

  static const String tournamentsKey = 'braketly_mock_tournaments_v1';
  static const String registrationsKey = 'braketly_mock_registrations_v1';

  // ---------------------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------------------

  @override
  Future<List<Tournament>> getTournaments() async {
    final store = await _load();
    return [...store.tournaments]
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
  }

  @override
  Future<Tournament> getTournamentById(String tournamentId) async {
    final store = await _load();
    return _findTournament(store, tournamentId);
  }

  @override
  Future<List<Registration>> getMyRegistrations() async {
    final session = await _requireSession();
    final store = await _load();
    return store.registrations
        .where((r) => r.userId == session.userId)
        .toList()
      ..sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
  }

  @override
  Future<List<Registration>> getTournamentRegistrations(
    String tournamentId,
  ) async {
    final store = await _load();
    return store.registrations
        .where((r) => r.tournamentId == tournamentId)
        .toList()
      ..sort((a, b) => a.registeredAt.compareTo(b.registeredAt));
  }

  // ---------------------------------------------------------------------------
  // Organizer CRUD
  // ---------------------------------------------------------------------------

  @override
  Future<Tournament> createTournament({
    required String title,
    required GameProvider game,
    TournamentFormat format = TournamentFormat.singleElimination,
    required String venue,
    required DateTime startDate,
    required int maxPlayers,
  }) async {
    final session = await _requireOrganizer();
    final cleanTitle = title.trim();
    final cleanVenue = venue.trim();
    _validateFields(cleanTitle, cleanVenue, maxPlayers);

    final store = await _load();
    final tournament = Tournament(
      id: const Uuid().v4(),
      title: cleanTitle,
      game: game.name,
      format: format,
      venue: cleanVenue,
      startDate: startDate,
      maxPlayers: maxPlayers,
      registeredCount: 0,
      organizerId: session.userId,
    );
    store.tournaments.add(tournament);
    await _saveTournaments(store.tournaments);
    return tournament;
  }

  @override
  Future<Tournament> updateTournament({
    required String tournamentId,
    required String title,
    required GameProvider game,
    TournamentFormat format = TournamentFormat.singleElimination,
    required String venue,
    required DateTime startDate,
    required int maxPlayers,
  }) async {
    final session = await _requireOrganizer();
    final cleanTitle = title.trim();
    final cleanVenue = venue.trim();
    _validateFields(cleanTitle, cleanVenue, maxPlayers);

    final store = await _load();
    final existing = _findTournament(store, tournamentId);
    _requireOwnership(existing, session);
    if (maxPlayers < existing.registeredCount) {
      throw AppException(
        'Max players cannot be lower than the '
        '${existing.registeredCount} players already registered.',
      );
    }

    final updated = existing.copyWith(
      title: cleanTitle,
      game: game.name,
      format: format,
      venue: cleanVenue,
      startDate: startDate,
      maxPlayers: maxPlayers,
    );
    final tournaments = [
      for (final t in store.tournaments) t.id == tournamentId ? updated : t,
    ];
    final registrations = [
      for (final r in store.registrations)
        r.tournamentId == tournamentId
            ? r.copyWith(tournamentTitle: cleanTitle)
            : r,
    ];
    await _saveTournaments(tournaments);
    await _saveRegistrations(registrations);
    return updated;
  }

  @override
  Future<void> deleteTournament(String tournamentId) async {
    final session = await _requireOrganizer();
    final store = await _load();
    final existing = _findTournament(store, tournamentId);
    _requireOwnership(existing, session);

    await _saveTournaments(
      store.tournaments.where((t) => t.id != tournamentId).toList(),
    );
    await _saveRegistrations(
      store.registrations.where((r) => r.tournamentId != tournamentId).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Registration
  // ---------------------------------------------------------------------------

  @override
  Future<Registration> registerForTournament(String tournamentId) async {
    final session = await _requireSession();
    final store = await _load();
    final tournament = _findTournament(store, tournamentId);

    final alreadyRegistered = store.registrations.any(
      (r) =>
          r.tournamentId == tournamentId &&
          r.userId == session.userId &&
          r.status != RegistrationStatus.cancelled,
    );
    if (alreadyRegistered) {
      throw const AppException(
        'You are already registered for this tournament.',
      );
    }
    if (tournament.isFull) {
      throw const AppException('Tournament is full.');
    }

    final registration = Registration(
      id: const Uuid().v4(),
      tournamentId: tournament.id,
      tournamentTitle: tournament.title,
      userId: session.userId,
      playerDisplayName: session.displayName,
      // Opaque, single-purpose token — never derived from userId/email.
      qrToken: const Uuid().v4(),
      status: RegistrationStatus.registered,
      registeredAt: DateTime.now(),
    );
    final registrations = [...store.registrations, registration];
    final tournaments = [
      for (final t in store.tournaments)
        t.id == tournamentId
            ? t.copyWith(registeredCount: t.registeredCount + 1)
            : t,
    ];
    await _saveRegistrations(registrations);
    await _saveTournaments(tournaments);
    return registration;
  }

  @override
  Future<CheckInResult> checkInByQrToken({
    required String tournamentId,
    required String qrToken,
  }) async {
    final session = await _requireSession();
    if (!_isOrganizer(session)) {
      throw const AppException('Only organizers can check in players.');
    }

    final token = qrToken.trim();
    if (token.isEmpty) {
      return const CheckInResult(
        success: false,
        message: 'QR code is empty or unreadable.',
      );
    }

    final store = await _load();
    final tournament = _findTournament(store, tournamentId);
    final canManage = tournament.organizerId == session.userId ||
        tournament.organizerId == MockSeedData.seedOrganizerId;
    if (!canManage) {
      throw const AppException('You do not manage this tournament.');
    }

    final reg =
        store.registrations.where((r) => r.qrToken == token).firstOrNull;
    if (reg == null) {
      return const CheckInResult(
        success: false,
        message: 'Invalid QR code. No matching registration found.',
      );
    }
    if (reg.tournamentId != tournamentId) {
      return CheckInResult(
        success: false,
        message:
            'This QR pass is for "${reg.tournamentTitle}", not this tournament.',
      );
    }

    switch (reg.status) {
      case RegistrationStatus.cancelled:
        return CheckInResult(
          success: false,
          message: 'This registration was cancelled.',
          playerDisplayName: reg.playerDisplayName,
          status: reg.status,
        );
      case RegistrationStatus.checkedIn:
        return CheckInResult(
          success: false,
          message: 'Already checked in',
          playerDisplayName: reg.playerDisplayName,
          status: RegistrationStatus.checkedIn,
          checkedInAt: reg.checkedInAt,
        );
      case RegistrationStatus.registered:
        final now = DateTime.now();
        final updated = reg.copyWith(
          status: RegistrationStatus.checkedIn,
          checkedInAt: now,
        );
        // Persist the full list in a single write so the update is atomic.
        await _saveRegistrations([
          for (final r in store.registrations) r.id == reg.id ? updated : r,
        ]);
        return CheckInResult(
          success: true,
          message: 'Checked in successfully',
          playerDisplayName: reg.playerDisplayName,
          status: RegistrationStatus.checkedIn,
          checkedInAt: now,
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Permission helpers
  // ---------------------------------------------------------------------------

  Future<AuthSession> _requireSession() async {
    final session = await auth.getCurrentSession();
    if (session == null) {
      throw const AppException('No active session. Please log in again.');
    }
    return session;
  }

  Future<AuthSession> _requireOrganizer() async {
    final session = await _requireSession();
    if (!_isOrganizer(session)) {
      throw const AppException('Only organizers can manage tournaments.');
    }
    return session;
  }

  bool _isOrganizer(AuthSession session) => session.role == UserRole.organizer;

  void _requireOwnership(Tournament tournament, AuthSession session) {
    final canManage = tournament.organizerId == session.userId ||
        tournament.organizerId == MockSeedData.seedOrganizerId;
    if (!canManage) {
      throw const AppException('You can only manage tournaments you created.');
    }
  }

  void _validateFields(String title, String venue, int maxPlayers) {
    if (title.isEmpty) throw const AppException('Title is required.');
    if (venue.isEmpty) throw const AppException('Venue is required.');
    if (maxPlayers < 2) {
      throw const AppException('Max players must be at least 2.');
    }
  }

  Tournament _findTournament(_Store store, String tournamentId) {
    final t = store.tournaments.where((t) => t.id == tournamentId).firstOrNull;
    if (t == null) throw const AppException('Tournament not found.');
    return t;
  }

  // ---------------------------------------------------------------------------
  // Storage
  // ---------------------------------------------------------------------------

  /// Loads both lists and re-derives every `registeredCount` from the stored
  /// non-cancelled registrations, persisting any correction.
  Future<_Store> _load() async {
    final prefs = await SharedPreferences.getInstance();

    final registrations = _decodeList(
          prefs.getString(registrationsKey),
          Registration.fromJson,
        ) ??
        <Registration>[];

    // Seed only when the key is missing or corrupted, so an organizer who
    // deletes every tournament doesn't see the seeds come back.
    var tournaments = _decodeList(
      prefs.getString(tournamentsKey),
      Tournament.fromJson,
    );
    if (tournaments == null) {
      tournaments = MockSeedData.tournaments();
      await _saveTournaments(tournaments);
    }

    final counts = <String, int>{};
    for (final r in registrations) {
      if (r.status == RegistrationStatus.cancelled) continue;
      counts[r.tournamentId] = (counts[r.tournamentId] ?? 0) + 1;
    }
    var changed = false;
    final synced = <Tournament>[];
    for (final t in tournaments) {
      final actual = counts[t.id] ?? 0;
      if (actual != t.registeredCount) {
        changed = true;
        synced.add(t.copyWith(registeredCount: actual));
      } else {
        synced.add(t);
      }
    }
    if (changed) await _saveTournaments(synced);

    return _Store(synced, registrations);
  }

  /// Returns null when [raw] is missing or not a JSON list; skips bad items.
  List<T>? _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      final items = <T>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        try {
          items.add(fromJson(item));
        } catch (_) {
          // Skip a single malformed record.
        }
      }
      return items;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveTournaments(List<Tournament> tournaments) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      tournamentsKey,
      jsonEncode(tournaments.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> _saveRegistrations(List<Registration> registrations) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      registrationsKey,
      jsonEncode(registrations.map((r) => r.toJson()).toList()),
    );
  }
}

class _Store {
  _Store(this.tournaments, this.registrations);

  final List<Tournament> tournaments;
  final List<Registration> registrations;
}
