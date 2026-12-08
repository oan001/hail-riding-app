abstract interface class AuthRepository {
  Future<void> ensureSession();
  Future<String?> accessToken();
  Future<String> refreshSession();
}
