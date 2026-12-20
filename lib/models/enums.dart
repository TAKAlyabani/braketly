enum UserRole { player, organizer }

enum GameProvider { riotLol, steamDota2 }

enum RegistrationStatus { registered, checkedIn, cancelled }

/// Display-only tournament format (no bracket logic in the prototype).
enum TournamentFormat { singleElimination, doubleElimination, roundRobin, swiss }

extension TournamentFormatLabel on TournamentFormat {
  String get label => switch (this) {
        TournamentFormat.singleElimination => 'Single Elimination',
        TournamentFormat.doubleElimination => 'Double Elimination',
        TournamentFormat.roundRobin => 'Round Robin',
        TournamentFormat.swiss => 'Swiss',
      };
}

extension EnumParsing on String? {
  /// Case-insensitive match against each value's `.name`; returns [fallback]
  /// when null or unknown.
  T toEnumOr<T extends Enum>(List<T> values, T fallback) {
    final raw = this?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return fallback;
    for (final value in values) {
      if (value.name.toLowerCase() == raw) return value;
    }
    return fallback;
  }
}
