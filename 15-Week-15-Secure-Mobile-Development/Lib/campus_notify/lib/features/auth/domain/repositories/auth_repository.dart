import '../../../../core/failures.dart';
import '../entities/auth_session.dart';

abstract class AuthRepository {
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  });

  Future<({String? refreshedToken, Failure? failure})> refresh(
    String refreshToken,
  );

  Future<void> revokeSession(String? refreshToken);
}
