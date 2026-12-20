import 'auth_repository.dart';
import 'mock/mock_auth_repository.dart';
import 'mock/mock_player_card_repository.dart';
import 'mock/mock_tournament_repository.dart';
import 'player_card_repository.dart';
import 'tournament_repository.dart';

/// Single place where the app's data layer is wired (mock now, API later).
class AppRepositories {
  const AppRepositories({
    required this.auth,
    required this.playerCards,
    required this.tournaments,
  });

  final AuthRepository auth;
  final PlayerCardRepository playerCards;
  final TournamentRepository tournaments;

  factory AppRepositories.mock() {
    final mockAuth = MockAuthRepository();
    return AppRepositories(
      auth: mockAuth,
      playerCards: MockPlayerCardRepository(mockAuth),
      tournaments: MockTournamentRepository(mockAuth),
    );
  }

  // Phase 2 (ASP.NET Core):
  // factory AppRepositories.api({required String baseUrl}) {
  //   final apiAuth = ApiAuthRepository(baseUrl: baseUrl);
  //   return AppRepositories(
  //     auth: apiAuth,
  //     playerCards: ApiPlayerCardRepository(baseUrl: baseUrl, auth: apiAuth),
  //     tournaments: ApiTournamentRepository(baseUrl: baseUrl, auth: apiAuth),
  //   );
  // }
}
