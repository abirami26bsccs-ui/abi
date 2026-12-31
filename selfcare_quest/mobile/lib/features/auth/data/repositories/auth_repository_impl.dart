import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl();

  @override
  Future<void> signOut() async {
    throw UnimplementedError('Connect sign-out to the configured auth provider.');
  }
}
