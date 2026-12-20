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
    required String venue,
    required DateTime startDate,
    required int maxPlayers,
  });

  Future<Registration> registerForTournament(String tournamentId);

  Future<List<Registration>> getMyRegistrations();

  Future<List<Registration>> getTournamentRegistrations(String tournamentId);

  Future<CheckInResult> checkInByQrToken({
    required String tournamentId,
    required String qrToken,
  });
}
