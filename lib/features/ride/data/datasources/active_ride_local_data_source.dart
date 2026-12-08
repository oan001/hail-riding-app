import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/active_ride_store.dart';

class ActiveRideLocalDataSource implements ActiveRideStore {
  const ActiveRideLocalDataSource(this._prefs);

  static const _key = 'active_ride_id';
  final SharedPreferences _prefs;

  @override
  String? read() => _prefs.getString(_key);

  @override
  Future<void> save(String rideId) => _prefs.setString(_key, rideId);

  @override
  Future<void> clear() => _prefs.remove(_key);
}
