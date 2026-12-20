import 'enums.dart';

class Tournament {
  const Tournament({
    required this.id,
    required this.title,
    required this.game,
    this.format = TournamentFormat.singleElimination,
    required this.venue,
    required this.startDate,
    required this.maxPlayers,
    required this.registeredCount,
    required this.organizerId,
  });

  final String id;
  final String title;

  /// Game identifier, stored as a [GameProvider] `.name` (e.g. `riotLol`).
  final String game;
  final TournamentFormat format;
  final String venue;
  final DateTime startDate;
  final int maxPlayers;
  final int registeredCount;
  final String organizerId;

  bool get isFull => registeredCount >= maxPlayers;

  Tournament copyWith({
    String? id,
    String? title,
    String? game,
    TournamentFormat? format,
    String? venue,
    DateTime? startDate,
    int? maxPlayers,
    int? registeredCount,
    String? organizerId,
  }) {
    return Tournament(
      id: id ?? this.id,
      title: title ?? this.title,
      game: game ?? this.game,
      format: format ?? this.format,
      venue: venue ?? this.venue,
      startDate: startDate ?? this.startDate,
      maxPlayers: maxPlayers ?? this.maxPlayers,
      registeredCount: registeredCount ?? this.registeredCount,
      organizerId: organizerId ?? this.organizerId,
    );
  }

  factory Tournament.fromJson(Map<String, dynamic> json) {
    return Tournament(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      game: json['game'] as String? ?? '',
      format: (json['format'] as String?)?.toEnumOr(
            TournamentFormat.values,
            TournamentFormat.singleElimination,
          ) ??
          TournamentFormat.singleElimination,
      venue: json['venue'] as String? ?? '',
      startDate: DateTime.parse(json['startDate'] as String),
      maxPlayers: (json['maxPlayers'] as num?)?.toInt() ?? 0,
      registeredCount: (json['registeredCount'] as num?)?.toInt() ?? 0,
      organizerId: json['organizerId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'game': game,
        'format': format.name,
        'venue': venue,
        'startDate': startDate.toIso8601String(),
        'maxPlayers': maxPlayers,
        'registeredCount': registeredCount,
        'organizerId': organizerId,
      };
}
