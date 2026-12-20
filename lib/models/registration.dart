import 'enums.dart';

class Registration {
  const Registration({
    required this.id,
    required this.tournamentId,
    required this.tournamentTitle,
    required this.userId,
    required this.playerDisplayName,
    required this.qrToken,
    required this.status,
    required this.registeredAt,
    this.checkedInAt,
  });

  final String id;
  final String tournamentId;
  final String tournamentTitle;
  final String userId;
  final String playerDisplayName;
  final String qrToken;
  final RegistrationStatus status;
  final DateTime registeredAt;
  final DateTime? checkedInAt;

  Registration copyWith({
    String? id,
    String? tournamentId,
    String? tournamentTitle,
    String? userId,
    String? playerDisplayName,
    String? qrToken,
    RegistrationStatus? status,
    DateTime? registeredAt,
    DateTime? checkedInAt,
  }) {
    return Registration(
      id: id ?? this.id,
      tournamentId: tournamentId ?? this.tournamentId,
      tournamentTitle: tournamentTitle ?? this.tournamentTitle,
      userId: userId ?? this.userId,
      playerDisplayName: playerDisplayName ?? this.playerDisplayName,
      qrToken: qrToken ?? this.qrToken,
      status: status ?? this.status,
      registeredAt: registeredAt ?? this.registeredAt,
      checkedInAt: checkedInAt ?? this.checkedInAt,
    );
  }

  factory Registration.fromJson(Map<String, dynamic> json) {
    final checkedIn = json['checkedInAt'] as String?;
    return Registration(
      id: json['id'] as String? ?? '',
      tournamentId: json['tournamentId'] as String? ?? '',
      tournamentTitle: json['tournamentTitle'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      playerDisplayName: json['playerDisplayName'] as String? ?? '',
      qrToken: json['qrToken'] as String? ?? '',
      status: (json['status'] as String?).toEnumOr(
        RegistrationStatus.values,
        RegistrationStatus.registered,
      ),
      registeredAt: DateTime.parse(json['registeredAt'] as String),
      checkedInAt: checkedIn == null ? null : DateTime.parse(checkedIn),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tournamentId': tournamentId,
        'tournamentTitle': tournamentTitle,
        'userId': userId,
        'playerDisplayName': playerDisplayName,
        'qrToken': qrToken,
        'status': status.name,
        'registeredAt': registeredAt.toIso8601String(),
        'checkedInAt': checkedInAt?.toIso8601String(),
      };
}
