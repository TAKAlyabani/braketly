import 'enums.dart';

class CheckInResult {
  const CheckInResult({
    required this.success,
    required this.message,
    this.playerDisplayName,
    this.status,
    this.checkedInAt,
  });

  final bool success;
  final String message;
  final String? playerDisplayName;
  final RegistrationStatus? status;
  final DateTime? checkedInAt;

  factory CheckInResult.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status'] as String?;
    final checkedIn = json['checkedInAt'] as String?;
    return CheckInResult(
      success: json['success'] as bool? ?? false,
      message: json['message'] as String? ?? '',
      playerDisplayName: json['playerDisplayName'] as String?,
      status: rawStatus?.toEnumOr(
        RegistrationStatus.values,
        RegistrationStatus.registered,
      ),
      checkedInAt: checkedIn == null ? null : DateTime.parse(checkedIn),
    );
  }
}
