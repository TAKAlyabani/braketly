class Tournament {
  const Tournament({
    required this.id,
    required this.title,
    required this.game,
    required this.venue,
    required this.startDate,
    required this.maxPlayers,
    required this.registeredCount,
    required this.organizerId,
  });

  final String id;
  final String title;
  final String game;
  final String venue;
  final DateTime startDate;
  final int maxPlayers;
  final int registeredCount;
  final String organizerId;

  bool get isFull => registeredCount >= maxPlayers;

  factory Tournament.fromJson(Map<String, dynamic> json) {
    return Tournament(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      game: json['game'] as String? ?? '',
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
        'venue': venue,
        'startDate': startDate.toIso8601String(),
        'maxPlayers': maxPlayers,
        'registeredCount': registeredCount,
        'organizerId': organizerId,
      };
}
