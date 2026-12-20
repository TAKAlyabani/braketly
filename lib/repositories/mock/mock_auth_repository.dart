// PROTOTYPE ONLY: Local mock authentication using shared_preferences. Real password hashing and JWT issuance will live in ASP.NET Core (Phase 2).

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../auth_repository.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository();

  static const String usersKey = 'braketly_mock_users_v1';
  static const String sessionKey = 'braketly_mock_session_v1';
  static const Duration _networkDelay = Duration(milliseconds: 350);

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  // ---------------------------------------------------------------------------
  // AuthRepository
  // ---------------------------------------------------------------------------

  @override
  Future<AuthSession?> getCurrentSession() async {
    final prefs = await _prefs;
    await _ensureSeeded(prefs);
    final raw = prefs.getString(sessionKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      final session = AuthSession.fromJson(decoded);
      if (session.token.isEmpty || session.userId.isEmpty) {
        throw const FormatException();
      }
      return session;
    } catch (_) {
      // Corrupted session: drop it so the app falls back to the login screen.
      await prefs.remove(sessionKey);
      return null;
    }
  }

  @override
  Future<AuthSession> signUp({
    required String displayName,
    required String email,
    required String password,
    required UserRole role,
    int? age,
    String? country,
  }) async {
    await Future<void>.delayed(_networkDelay);

    final name = displayName.trim();
    final normalizedEmail = _normalizeEmail(email);
    if (name.isEmpty) {
      throw const AppException('Display name is required.');
    }
    if (normalizedEmail.isEmpty) {
      throw const AppException('Email is required.');
    }
    if (password.isEmpty) {
      throw const AppException('Password is required.');
    }

    final prefs = await _prefs;
    final users = await _loadUsers(prefs);
    if (users.any((u) => u.email == normalizedEmail)) {
      throw const AppException('An account with this email already exists.');
    }

    final trimmedCountry = country?.trim();
    final user = _MockUser(
      userId: const Uuid().v4(),
      displayName: name,
      email: normalizedEmail,
      password: password,
      role: role,
      age: age,
      country:
          (trimmedCountry == null || trimmedCountry.isEmpty) ? null : trimmedCountry,
    );
    users.add(user);
    await _saveUsers(prefs, users);

    return _startSession(prefs, user);
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(_networkDelay);

    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail.isEmpty || password.isEmpty) {
      throw const AppException('Email and password are required.');
    }

    final prefs = await _prefs;
    final users = await _loadUsers(prefs);
    _MockUser? match;
    for (final u in users) {
      if (u.email == normalizedEmail && u.password == password) {
        match = u;
        break;
      }
    }
    if (match == null) {
      throw const AppException('Invalid email or password.');
    }

    return _startSession(prefs, match);
  }

  @override
  Future<AuthSession> updateProfileDetails({int? age, String? country}) async {
    await Future<void>.delayed(_networkDelay);

    final current = await getCurrentSession();
    if (current == null) {
      throw const AppException('No active session. Please log in again.');
    }

    final prefs = await _prefs;
    final users = await _loadUsers(prefs);
    final index = users.indexWhere((u) => u.userId == current.userId);
    if (index == -1) {
      throw const AppException('No active session. Please log in again.');
    }

    final trimmedCountry = country?.trim();
    final newCountry =
        (trimmedCountry == null || trimmedCountry.isEmpty) ? null : trimmedCountry;

    // Full replacement (PUT semantics): a null age/country clears the value.
    // 1) Update the persisted user record.
    final old = users[index];
    final updatedUser = _MockUser(
      userId: old.userId,
      displayName: old.displayName,
      email: old.email,
      password: old.password,
      role: old.role,
      age: age,
      country: newCountry,
    );
    users[index] = updatedUser;
    await _saveUsers(prefs, users);

    // 2) Update the persisted session.
    final updatedSession = AuthSession(
      token: current.token,
      userId: current.userId,
      displayName: current.displayName,
      email: current.email,
      role: current.role,
      age: updatedUser.age,
      country: updatedUser.country,
    );
    await prefs.setString(sessionKey, jsonEncode(updatedSession.toJson()));
    return updatedSession;
  }

  @override
  Future<void> logout() async {
    final prefs = await _prefs;
    // Only the session is cleared; registered users are preserved.
    await prefs.remove(sessionKey);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String _normalizeEmail(String email) => email.trim().toLowerCase();

  Future<AuthSession> _startSession(
    SharedPreferences prefs,
    _MockUser user,
  ) async {
    final session = AuthSession(
      token: const Uuid().v4(),
      userId: user.userId,
      displayName: user.displayName,
      email: user.email,
      role: user.role,
      age: user.age,
      country: user.country,
    );
    await prefs.setString(sessionKey, jsonEncode(session.toJson()));
    return session;
  }

  Future<void> _ensureSeeded(SharedPreferences prefs) async {
    await _loadUsers(prefs);
  }

  /// Loads users, seeding demo accounts when storage is empty or corrupted.
  Future<List<_MockUser>> _loadUsers(SharedPreferences prefs) async {
    final raw = prefs.getString(usersKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final users = decoded
              .whereType<Map<String, dynamic>>()
              .map(_MockUser.fromJson)
              .where((u) => u.userId.isNotEmpty && u.email.isNotEmpty)
              .toList();
          if (users.isNotEmpty) return users;
        }
      } catch (_) {
        // Fall through and reseed.
      }
    }
    final seeded = _seedUsers();
    await _saveUsers(prefs, seeded);
    return seeded;
  }

  Future<void> _saveUsers(SharedPreferences prefs, List<_MockUser> users) {
    return prefs.setString(
      usersKey,
      jsonEncode(users.map((u) => u.toJson()).toList()),
    );
  }

  List<_MockUser> _seedUsers() => [
        _MockUser(
          userId: const Uuid().v4(),
          displayName: 'Zaid_LoL',
          email: 'player@braketly.local',
          password: 'Player123!',
          role: UserRole.player,
          age: 21,
          country: 'Jordan',
        ),
        _MockUser(
          userId: const Uuid().v4(),
          displayName: 'CampusTO',
          email: 'organizer@braketly.local',
          password: 'Org123!',
          role: UserRole.organizer,
          age: 24,
          country: 'Jordan',
        ),
      ];
}

/// Internal mock user record (includes the plain-text prototype password).
class _MockUser {
  const _MockUser({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.password,
    required this.role,
    this.age,
    this.country,
  });

  final String userId;
  final String displayName;
  final String email;
  final String password;
  final UserRole role;
  final int? age;
  final String? country;

  factory _MockUser.fromJson(Map<String, dynamic> json) => _MockUser(
        userId: json['userId'] as String? ?? '',
        displayName: json['displayName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        password: json['password'] as String? ?? '',
        role: (json['role'] as String?)
            .toEnumOr(UserRole.values, UserRole.player),
        age: (json['age'] as num?)?.toInt(),
        country: json['country'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'displayName': displayName,
        'email': email,
        'password': password,
        'role': role.name,
        'age': age,
        'country': country,
      };
}
