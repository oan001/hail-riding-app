import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/connectivity/connectivity_service.dart';

class ConnectivityCubit extends Cubit<bool> {
  ConnectivityCubit(ConnectivityService service) : super(true) {
    _subscription = service.onStatusChange.listen(emit);
  }

  late final StreamSubscription<bool> _subscription;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
