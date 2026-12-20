import '../models/auth_session.dart';
import '../models/enums.dart';

abstract interface class AuthRepository {
  Future<AuthSession?> getCurrentSession();

  Future<AuthSession> signUp({
    required String displayName,
    required String email,
    required String password,
    required UserRole role,
    int? age,
    String? country,
  });

  Future<AuthSession> login({
    required String email,
    required String password,
  });

  /// Full replacement (PUT semantics): passing `null` clears that value.
  Future<AuthSession> updateProfileDetails({int? age, String? country});

  Future<void> logout();
}
