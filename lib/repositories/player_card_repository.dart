import '../models/enums.dart';
import '../models/player_card.dart';

abstract interface class PlayerCardRepository {
  Future<PlayerCard?> searchPlayer({
    required GameProvider provider,
    required String query,
  });

  Future<PlayerCard?> getLinkedCard(String userId);

  Future<PlayerCard> linkAndRefresh({
    required GameProvider provider,
    required String query,
  });

  Future<PlayerCard> refreshCard(String playerCardId);
}
