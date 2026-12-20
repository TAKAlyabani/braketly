import 'enums.dart';

class AuthSession {
  const AuthSession({
    required this.token,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.role,
    this.age,
    this.country,
  });

  final String token;
  final String userId;
  final String displayName;
  final String email;
  final UserRole role;
  final int? age;
  final String? country;

  AuthSession copyWith({
    String? token,
    String? userId,
    String? displayName,
    String? email,
    UserRole? role,
    int? age,
    String? country,
  }) {
    return AuthSession(
      token: token ?? this.token,
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      role: role ?? this.role,
      age: age ?? this.age,
      country: country ?? this.country,
    );
  }

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      token: json['token'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: (json['role'] as String?)
          .toEnumOr(UserRole.values, UserRole.player),
      age: (json['age'] as num?)?.toInt(),
      country: json['country'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'token': token,
        'userId': userId,
        'displayName': displayName,
        'email': email,
        'role': role.name,
        'age': age,
        'country': country,
      };
}
