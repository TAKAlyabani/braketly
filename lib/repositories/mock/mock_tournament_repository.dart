import '../../core/errors/app_exception.dart';
import '../../models/check_in_result.dart';
import '../../models/enums.dart';
import '../../models/registration.dart';
import '../../models/tournament.dart';
import '../auth_repository.dart';
import '../tournament_repository.dart';

/// Day 1 stub. Tournament logic arrives on Day 2, QR check-in on Day 3.
class MockTournamentRepository implements TournamentRepository {
  MockTournamentRepository(this.auth);

  final AuthRepository auth;

  static const _locked =
      AppException('Tournaments and QR check-in unlock on Days 2–3.');

  @override
  Future<List<Tournament>> getTournaments() async => <Tournament>[];

  @override
  Future<Tournament> getTournamentById(String tournamentId) async =>
      throw _locked;

  @override
  Future<Tournament> createTournament({
    required String title,
    required GameProvider game,
    required String venue,
    required DateTime startDate,
    required int maxPlayers,
  }) async =>
      throw _locked;

  @override
  Future<Registration> registerForTournament(String tournamentId) async =>
      throw _locked;

  @override
  Future<List<Registration>> getMyRegistrations() async => <Registration>[];

  @override
  Future<List<Registration>> getTournamentRegistrations(
    String tournamentId,
  ) async =>
      <Registration>[];

  @override
  Future<CheckInResult> checkInByQrToken({
    required String tournamentId,
    required String qrToken,
  }) async =>
      throw _locked;
}
