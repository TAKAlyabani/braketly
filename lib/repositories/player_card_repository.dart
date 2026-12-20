import '../models/enums.dart';
import '../models/player_card.dart';

abstract interface class PlayerCardRepository {
  /// All cards for [provider]; an empty [query] returns every card.
  Future<List<PlayerCard>> searchPlayers({
    required GameProvider provider,
    String query = '',
  });

  Future<PlayerCard?> searchPlayer({
    required GameProvider provider,
    required String query,
  });

  Future<PlayerCard?> getLinkedCard(String userId);

  Future<PlayerCard> linkAndRefresh({
    required GameProvider provider,
    required String query,
  });

  /// Unlinks the current user's card (no-op when nothing is linked).
  Future<void> unlinkCard();

  Future<PlayerCard> refreshCard(String playerCardId);
}
