import '../../models/enums.dart';
import '../../models/player_card.dart';
import '../../models/tournament.dart';

/// Day 2 prototype seed data. Dates are relative to "now" so seeded
/// tournaments are always upcoming on first run.
class MockSeedData {
  MockSeedData._();

  static const String seedOrganizerId = 'seed-organizer';

  static List<PlayerCard> playerCards() {
    final now = DateTime.now();
    return [
      // --- Riot (League of Legends) ---
      PlayerCard(
        id: 'seed-card-lol-zaid',
        displayName: 'Zaid_LoL',
        provider: GameProvider.riotLol,
        providerAccountId: 'seed-puuid-zaid-eune',
        inGameTag: 'Zaid#EUNE',
        rankLabel: 'Diamond II 45 LP',
        wins: 142,
        losses: 118,
        age: 21,
        country: 'Jordan',
        lastSyncedAt: now.subtract(const Duration(hours: 3)),
      ),
      PlayerCard(
        id: 'seed-card-lol-lina',
        displayName: 'LinaMid',
        provider: GameProvider.riotLol,
        providerAccountId: 'seed-puuid-lina-euw',
        inGameTag: 'Lina#EUW',
        rankLabel: 'Emerald IV 12 LP',
        wins: 96,
        losses: 91,
        age: 23,
        country: 'Saudi Arabia',
        lastSyncedAt: now.subtract(const Duration(days: 2)),
      ),
      PlayerCard(
        id: 'seed-card-lol-tariq',
        displayName: 'TariqJG',
        provider: GameProvider.riotLol,
        providerAccountId: 'seed-puuid-tariq-eune',
        inGameTag: 'Tariq#EUNE',
        rankLabel: 'Gold I 88 LP',
        wins: 61,
        losses: 66,
        age: 19,
        country: 'Egypt',
        lastSyncedAt: now.subtract(const Duration(minutes: 40)),
      ),
      PlayerCard(
        id: 'seed-card-lol-jihun',
        displayName: 'JihunTop',
        provider: GameProvider.riotLol,
        providerAccountId: 'seed-puuid-jihun-kr',
        inGameTag: 'Jihun#KR1',
        rankLabel: 'Master 142 LP',
        wins: 311,
        losses: 254,
        age: 25,
        country: 'South Korea',
        lastSyncedAt: now.subtract(const Duration(hours: 9)),
      ),
      // --- Steam (Dota 2) ---
      PlayerCard(
        id: 'seed-card-dota-karam',
        displayName: 'KaramDota',
        provider: GameProvider.steamDota2,
        providerAccountId: '76561198000000101',
        inGameTag: 'Alyabani',
        rankLabel: 'Divine 3',
        wins: 1204,
        losses: 1101,
        isVacBanned: false,
        age: 24,
        country: 'Jordan',
        lastSyncedAt: now.subtract(const Duration(hours: 1)),
      ),
      PlayerCard(
        id: 'seed-card-dota-omar',
        displayName: 'OmarPos1',
        provider: GameProvider.steamDota2,
        providerAccountId: '76561198000000202',
        inGameTag: 'OmarCarry',
        rankLabel: 'Ancient 5',
        wins: 845,
        losses: 820,
        isVacBanned: false,
        age: 20,
        country: 'Jordan',
        lastSyncedAt: now.subtract(const Duration(days: 4)),
      ),
      PlayerCard(
        id: 'seed-card-dota-rami',
        displayName: 'RamiSup',
        provider: GameProvider.steamDota2,
        providerAccountId: '76561198000000303',
        inGameTag: 'Rami_5',
        rankLabel: 'Legend 2',
        wins: 530,
        losses: 549,
        isVacBanned: true,
        age: 22,
        country: 'Palestine',
        lastSyncedAt: now.subtract(const Duration(hours: 20)),
      ),
      PlayerCard(
        id: 'seed-card-dota-mina',
        displayName: 'MinaOfflane',
        provider: GameProvider.steamDota2,
        providerAccountId: '76561198000000404',
        inGameTag: 'MinaGG',
        rankLabel: 'Immortal',
        wins: 2210,
        losses: 1905,
        isVacBanned: false,
        age: 26,
        country: 'UAE',
        lastSyncedAt: now.subtract(const Duration(minutes: 5)),
      ),
    ];
  }

  static List<Tournament> tournaments() {
    final today = DateTime.now();
    DateTime at(int daysAhead, int hour) =>
        DateTime(today.year, today.month, today.day + daysAhead, hour);

    return [
      Tournament(
        id: 'seed-tournament-amman-lol-cup',
        title: 'Amman Campus LoL Cup',
        game: GameProvider.riotLol.name,
        format: TournamentFormat.singleElimination,
        venue: 'University of Jordan — Student Hub, Amman',
        startDate: at(3, 18),
        maxPlayers: 16,
        registeredCount: 0,
        organizerId: seedOrganizerId,
      ),
      Tournament(
        id: 'seed-tournament-winter-dota-open',
        title: 'Jordan Winter Dota 2 Open',
        game: GameProvider.steamDota2.name,
        format: TournamentFormat.doubleElimination,
        venue: 'Abdali Boulevard Gaming Arena, Amman',
        startDate: at(8, 16),
        maxPlayers: 32,
        registeredCount: 0,
        organizerId: seedOrganizerId,
      ),
      Tournament(
        id: 'seed-tournament-friday-clash',
        title: 'University Friday 5v5 Clash',
        game: GameProvider.riotLol.name,
        format: TournamentFormat.roundRobin,
        venue: 'PSUT Esports Lab, Amman',
        startDate: at(13, 15),
        maxPlayers: 16,
        registeredCount: 0,
        organizerId: seedOrganizerId,
      ),
      Tournament(
        id: 'seed-tournament-downtown-lan',
        title: 'Downtown LAN Qualifier',
        game: GameProvider.steamDota2.name,
        format: TournamentFormat.swiss,
        venue: 'Rainbow Street LAN Café, Amman',
        startDate: at(21, 19),
        maxPlayers: 32,
        registeredCount: 0,
        organizerId: seedOrganizerId,
      ),
    ];
  }
}
