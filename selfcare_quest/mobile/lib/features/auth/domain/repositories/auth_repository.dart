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

  Future<AuthUser?> currentUser();

  Future<void> signOut();
}
