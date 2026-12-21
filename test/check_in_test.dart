import 'package:esports_hub/core/errors/app_exception.dart';
import 'package:esports_hub/models/enums.dart';
import 'package:esports_hub/models/registration.dart';
import 'package:esports_hub/repositories/mock/mock_auth_repository.dart';
import 'package:esports_hub/repositories/mock/mock_tournament_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lolCupId = 'seed-tournament-amman-lol-cup';
const _dotaOpenId = 'seed-tournament-winter-dota-open';

void main() {
  late MockAuthRepository auth;
  late MockTournamentRepository repo;
  late Registration lolReg;
  late Registration dotaReg;

  Future<void> loginAsOrganizer() =>
      auth.login(email: 'organizer@braketly.local', password: 'Org123!');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    auth = MockAuthRepository();
    repo = MockTournamentRepository(auth);

    await auth.login(email: 'player@braketly.local', password: 'Player123!');
    lolReg = await repo.registerForTournament(_lolCupId);
    dotaReg = await repo.registerForTournament(_dotaOpenId);
    await auth.logout();

    await loginAsOrganizer();
  });

  test('valid token checks the player in and persists', () async {
    final result = await repo.checkInByQrToken(
      tournamentId: _lolCupId,
      qrToken: lolReg.qrToken,
    );

    expect(result.success, isTrue);
    expect(result.status, RegistrationStatus.checkedIn);
    expect(result.checkedInAt, isNotNull);
    expect(result.playerDisplayName, lolReg.playerDisplayName);

    // Fresh repository instance reads straight from storage.
    final fresh = MockTournamentRepository(auth);
    final stored = (await fresh.getTournamentRegistrations(_lolCupId))
        .firstWhere((r) => r.id == lolReg.id);
    expect(stored.status, RegistrationStatus.checkedIn);
    expect(stored.checkedInAt, result.checkedInAt);
  });

  test('second scan reports already checked in and keeps original time',
      () async {
    final first = await repo.checkInByQrToken(
      tournamentId: _lolCupId,
      qrToken: lolReg.qrToken,
    );
    final second = await repo.checkInByQrToken(
      tournamentId: _lolCupId,
      qrToken: lolReg.qrToken,
    );

    expect(second.success, isFalse);
    expect(second.message, contains('Already checked in'));
    expect(second.status, RegistrationStatus.checkedIn);
    expect(second.checkedInAt, first.checkedInAt);
  });

  test('token from another tournament is rejected', () async {
    final result = await repo.checkInByQrToken(
      tournamentId: _lolCupId,
      qrToken: dotaReg.qrToken,
    );

    expect(result.success, isFalse);
    expect(result.message, contains(dotaReg.tournamentTitle));

    final stored = (await repo.getTournamentRegistrations(_dotaOpenId))
        .firstWhere((r) => r.id == dotaReg.id);
    expect(stored.status, RegistrationStatus.registered);
  });

  test('unknown token is rejected as invalid', () async {
    final result = await repo.checkInByQrToken(
      tournamentId: _lolCupId,
      qrToken: 'not-a-real-token',
    );

    expect(result.success, isFalse);
    expect(result.message, contains('Invalid QR'));
  });

  test('empty or whitespace token is rejected', () async {
    for (final token in ['', '   ']) {
      final result = await repo.checkInByQrToken(
        tournamentId: _lolCupId,
        qrToken: token,
      );
      expect(result.success, isFalse);
    }
  });

  test('non-organizer cannot check players in', () async {
    await auth.logout();
    await auth.login(email: 'player@braketly.local', password: 'Player123!');

    await expectLater(
      repo.checkInByQrToken(tournamentId: _lolCupId, qrToken: lolReg.qrToken),
      throwsA(isA<AppException>()),
    );
  });
}
