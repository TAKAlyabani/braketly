import '../models/check_in_result.dart';
import '../models/enums.dart';
import '../models/registration.dart';
import '../models/tournament.dart';

abstract interface class TournamentRepository {
  Future<List<Tournament>> getTournaments();

  Future<Tournament> getTournamentById(String tournamentId);

  Future<Tournament> createTournament({
    required String title,
    required GameProvider game,
    TournamentFormat format = TournamentFormat.singleElimination,
    required String venue,
    required DateTime startDate,
    required int maxPlayers,
  });

  Future<Tournament> updateTournament({
    required String tournamentId,
    required String title,
    required GameProvider game,
    TournamentFormat format = TournamentFormat.singleElimination,
    required String venue,
    required DateTime startDate,
    required int maxPlayers,
  });

  Future<void> deleteTournament(String tournamentId);

  Future<Registration> registerForTournament(String tournamentId);

  Future<List<Registration>> getMyRegistrations();

  Future<List<Registration>> getTournamentRegistrations(String tournamentId);

  Future<CheckInResult> checkInByQrToken({
    required String tournamentId,
    required String qrToken,
  });
}
