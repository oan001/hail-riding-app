import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_paths.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/utils/json_reader.dart';
import '../../domain/repositories/auth_repository.dart';

/// Mock-friendly device session: the backend issues a bearer token for this
/// device id. A real app would swap this for OTP / OAuth sign-in.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required ApiClient api,
    required TokenStorage storage,
    required String deviceId,
  })  : _api = api,
        _storage = storage,
        _deviceId = deviceId;

  final ApiClient _api;
  final TokenStorage _storage;
  final String _deviceId;

  @override
  Future<void> ensureSession() async {
    if (await _storage.read() != null) return;
    await refreshSession();
  }

  @override
  Future<String?> accessToken() => _storage.read();

  @override
  Future<String> refreshSession() async {
    final json = await _api.post(
      ApiPaths.session,
      data: {'deviceId': _deviceId},
      authenticated: false,
    );
    final token = parseResponse(() => json.req<String>('accessToken'));
    await _storage.write(token);
    return token;
  }
}
