import '../../../../core/data/api_client.dart';
import '../../../../core/data/api_exception.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._client);

  final ApiClient _client;

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final data = await _client.post(
      '/auth/register',
      authenticated: false,
      body: {
        'email': email.trim(),
        'password': password,
        'displayName': displayName.trim(),
      },
    ) as Map<String, dynamic>;
    final session = AuthSession.fromJson(data);
    await _client.sessionStore.saveToken(session.token);
    return session;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/login',
      authenticated: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    ) as Map<String, dynamic>;
    final session = AuthSession.fromJson(data);
    await _client.sessionStore.saveToken(session.token);
    return session;
  }

  @override
  Future<AuthUser?> currentUser() async {
    final token = await _client.sessionStore.readToken();
    if (token == null) return null;
    try {
      final data = await _client.get('/auth/me') as Map<String, dynamic>;
      return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _client.sessionStore.clearToken();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.post('/auth/logout');
    } on ApiException catch (error) {
      if (!error.isUnauthorized) rethrow;
    } finally {
      await _client.sessionStore.clearToken();
    }
  }
}
