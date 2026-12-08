import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/app_config.dart';
import '../../core/connectivity/connectivity_service.dart';
import '../../core/network/api_client.dart';
import '../../core/network/dio_factory.dart';
import '../../core/realtime/socket_transport.dart';
import '../../core/storage/token_storage.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/ensure_session.dart';
import '../../features/booking/data/repositories/booking_repository_impl.dart';
import '../../features/booking/domain/repositories/booking_repository.dart';
import '../../features/booking/domain/usecases/booking_usecases.dart';
import '../../features/booking/presentation/bloc/booking_bloc.dart';
import '../../features/home/data/driver_repository_impl.dart';
import '../../features/home/domain/nearby_drivers.dart';
import '../../features/home/presentation/cubit/nearby_drivers_cubit.dart';
import '../../features/places/data/place_repository_impl.dart';
import '../../features/places/domain/place_repository.dart';
import '../../features/places/presentation/bloc/place_search_bloc.dart';
import '../../features/ride/data/datasources/active_ride_local_data_source.dart';
import '../../features/ride/data/datasources/ride_remote_data_source.dart';
import '../../features/ride/data/realtime/ride_socket_client.dart';
import '../../features/ride/data/repositories/ride_repository_impl.dart';
import '../../features/ride/domain/repositories/active_ride_store.dart';
import '../../features/ride/domain/repositories/ride_repository.dart';
import '../../features/ride/domain/repositories/ride_tracking_repository.dart';
import '../../features/ride/domain/usecases/ride_usecases.dart';
import '../../features/ride/presentation/bloc/active_ride_bloc.dart';
import '../../features/splash/presentation/cubit/app_start_cubit.dart';
import '../../mock_backend/mock_http_adapter.dart';
import '../../mock_backend/mock_ride_server.dart';
import '../../mock_backend/mock_socket_transport.dart';
import '../../mock_backend/simulated_connectivity_service.dart';
import '../../mock_backend/simulation_settings.dart';
import '../connectivity_cubit.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies(AppConfig config) async {
  final prefs = await SharedPreferences.getInstance();

  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerSingleton<SharedPreferences>(prefs)
    ..registerLazySingleton<TokenStorage>(SecureTokenStorage.new);

  _registerBackend(config);
  _registerAuth(prefs);
  _registerPlaces();
  _registerHome();
  _registerBooking();
  _registerRide(config);
  _registerBlocs(config);
}

void _registerBackend(AppConfig config) {
  if (config.useMockBackend) {
    getIt
      ..registerSingleton<MockRideServer>(
        MockRideServer(),
        dispose: (server) => server.dispose(),
      )
      ..registerLazySingleton<SimulationSettings>(
        () => getIt<MockRideServer>().settings,
      );
  }

  getIt
    ..registerLazySingleton<ConnectivityService>(() {
      final device = DeviceConnectivityService();
      return config.useMockBackend
          ? SimulatedConnectivityService(device, getIt())
          : device;
    })
    ..registerLazySingleton<Dio>(
      () => createDio(
        config: config,
        readToken: () => getIt<AuthRepository>().accessToken(),
        refreshToken: () => getIt<AuthRepository>().refreshSession(),
        adapter: config.useMockBackend ? MockHttpClientAdapter(getIt()) : null,
      ),
    )
    ..registerLazySingleton<ApiClient>(() => ApiClient(getIt()))
    ..registerLazySingleton<SocketTransport>(
      () => config.useMockBackend
          ? MockSocketTransport(getIt())
          : const WebSocketTransport(),
    );
}

void _registerAuth(SharedPreferences prefs) {
  getIt
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        api: getIt(),
        storage: getIt(),
        deviceId: _deviceId(prefs),
      ),
    )
    ..registerFactory(() => EnsureSession(getIt()));
}

void _registerPlaces() {
  getIt
    ..registerLazySingleton<PlaceRepository>(() => const LocalPlaceRepository())
    ..registerFactory(() => SearchPlaces(getIt()))
    ..registerFactory(() => GetCurrentLocation(getIt()));
}

void _registerHome() {
  getIt
    ..registerLazySingleton<DriverRepository>(() => DriverRepositoryImpl(getIt()))
    ..registerFactory(() => GetNearbyDrivers(getIt()));
}

void _registerBooking() {
  getIt
    ..registerLazySingleton<BookingRepository>(() => BookingRepositoryImpl(getIt()))
    ..registerFactory(() => EstimateFares(getIt()))
    ..registerFactory(() => RequestRide(getIt()));
}

void _registerRide(AppConfig config) {
  getIt
    ..registerLazySingleton(() => RideRemoteDataSource(getIt()))
    ..registerLazySingleton<RideRepository>(() => RideRepositoryImpl(getIt()))
    ..registerLazySingleton<ActiveRideStore>(
      () => ActiveRideLocalDataSource(getIt()),
    )
    ..registerLazySingleton<RideTrackingRepository>(
      () => RideSocketClient(
        transport: getIt(),
        url: Uri.parse(config.socketUrl),
        token: () => getIt<AuthRepository>().accessToken(),
        heartbeat: config.socketHeartbeat,
      ),
      dispose: (client) => (client as RideSocketClient).dispose(),
    )
    ..registerFactory(() => GetRide(getIt()))
    ..registerFactory(() => CancelRide(getIt()))
    ..registerFactory(() => RestoreActiveRide(getIt(), getIt()));
}

void _registerBlocs(AppConfig config) {
  getIt
    ..registerLazySingleton(
      () => ActiveRideBloc(
        tracking: getIt(),
        getRide: getIt(),
        cancelRide: getIt(),
        store: getIt(),
        locationStaleAfter: config.locationStaleAfter,
      ),
      dispose: (bloc) => bloc.close(),
    )
    ..registerLazySingleton(
      () => BookingBloc(
        estimateFares: getIt(),
        requestRide: getIt(),
        getCurrentLocation: getIt(),
        connectivity: getIt(),
      ),
      dispose: (bloc) => bloc.close(),
    )
    ..registerLazySingleton(
      () => AppStartCubit(
        ensureSession: getIt(),
        restoreActiveRide: getIt(),
        activeRideBloc: getIt(),
      ),
    )
    ..registerLazySingleton(() => ConnectivityCubit(getIt()))
    ..registerFactory(() => PlaceSearchBloc(getIt()))
    ..registerFactory(() => NearbyDriversCubit(getIt()));
}

String _deviceId(SharedPreferences prefs) {
  const key = 'device_id';
  final existing = prefs.getString(key);
  if (existing != null) return existing;
  final id = const Uuid().v4();
  prefs.setString(key, id);
  return id;
}
