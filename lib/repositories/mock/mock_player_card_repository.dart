import '../../core/errors/app_exception.dart';
import '../../models/enums.dart';
import '../../models/player_card.dart';
import '../auth_repository.dart';
import '../player_card_repository.dart';

/// Day 1 stub. Real mock logic and seed data arrive on Day 2.
class MockPlayerCardRepository implements PlayerCardRepository {
  MockPlayerCardRepository(this.auth);

  final AuthRepository auth;

  static const _locked = AppException('Player cards unlock on Day 2.');

  @override
  Future<PlayerCard?> searchPlayer({
    required GameProvider provider,
    required String query,
  }) async =>
      null;

  @override
  Future<PlayerCard?> getLinkedCard(String userId) async => null;

  @override
  Future<PlayerCard> linkAndRefresh({
    required GameProvider provider,
    required String query,
  }) async =>
      throw _locked;

  @override
  Future<PlayerCard> refreshCard(String playerCardId) async => throw _locked;
}
