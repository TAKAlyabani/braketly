import 'enums.dart';

class PlayerCard {
  const PlayerCard({
    required this.id,
    this.userId,
    required this.displayName,
    required this.provider,
    required this.providerAccountId,
    required this.inGameTag,
    this.avatarUrl,
    required this.rankLabel,
    this.wins,
    this.losses,
    this.isVacBanned,
    this.age,
    this.country,
    required this.lastSyncedAt,
  });

  final String id;
  final String? userId;
  final String displayName;
  final GameProvider provider;
  final String providerAccountId;
  final String inGameTag;
  final String? avatarUrl;
  final String rankLabel;
  final int? wins;
  final int? losses;
  final bool? isVacBanned;
  final int? age;
  final String? country;
  final DateTime lastSyncedAt;

  /// Win rate in the range 0–1, or null when wins/losses are missing or sum to 0.
  double? get winRate {
    final w = wins;
    final l = losses;
    if (w == null || l == null) return null;
    final total = w + l;
    if (total <= 0) return null;
    return w / total;
  }

  PlayerCard copyWith({
    String? id,
    String? userId,
    String? displayName,
    GameProvider? provider,
    String? providerAccountId,
    String? inGameTag,
    String? avatarUrl,
    String? rankLabel,
    int? wins,
    int? losses,
    bool? isVacBanned,
    int? age,
    String? country,
    DateTime? lastSyncedAt,
  }) {
    return PlayerCard(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      provider: provider ?? this.provider,
      providerAccountId: providerAccountId ?? this.providerAccountId,
      inGameTag: inGameTag ?? this.inGameTag,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      rankLabel: rankLabel ?? this.rankLabel,
      wins: wins ?? this.wins,
      losses: losses ?? this.losses,
      isVacBanned: isVacBanned ?? this.isVacBanned,
      age: age ?? this.age,
      country: country ?? this.country,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  factory PlayerCard.fromJson(Map<String, dynamic> json) {
    return PlayerCard(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String?,
      displayName: json['displayName'] as String? ?? '',
      provider: (json['provider'] as String?)
          .toEnumOr(GameProvider.values, GameProvider.riotLol),
      providerAccountId: json['providerAccountId'] as String? ?? '',
      inGameTag: json['inGameTag'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      rankLabel: json['rankLabel'] as String? ?? '',
      wins: (json['wins'] as num?)?.toInt(),
      losses: (json['losses'] as num?)?.toInt(),
      isVacBanned: json['isVacBanned'] as bool?,
      age: (json['age'] as num?)?.toInt(),
      country: json['country'] as String?,
      lastSyncedAt: DateTime.parse(json['lastSyncedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'displayName': displayName,
        'provider': provider.name,
        'providerAccountId': providerAccountId,
        'inGameTag': inGameTag,
        'avatarUrl': avatarUrl,
        'rankLabel': rankLabel,
        'wins': wins,
        'losses': losses,
        'isVacBanned': isVacBanned,
        'age': age,
        'country': country,
        'lastSyncedAt': lastSyncedAt.toIso8601String(),
      };
}
