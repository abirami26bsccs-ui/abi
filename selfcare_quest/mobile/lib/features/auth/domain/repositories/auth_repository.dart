import '../entities/auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession> register({
    required String email,
    required String password,
    required String displayName,
  });

  Future<AuthSession> login({
    required String email,
    required String password,
  });

  Future<bool> refreshSession();

  Future<String> requestPasswordReset({required String email});

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  });

  Future<AuthUser?> currentUser();

  Future<void> signOut();
}
