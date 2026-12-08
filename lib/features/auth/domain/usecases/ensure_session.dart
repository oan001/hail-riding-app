import '../repositories/auth_repository.dart';

class EnsureSession {
  const EnsureSession(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.ensureSession();
}
