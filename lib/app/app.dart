import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/config/app_config.dart';
import '../features/booking/presentation/bloc/booking_bloc.dart';
import '../features/ride/presentation/bloc/active_ride_bloc.dart';
import '../features/splash/presentation/cubit/app_start_cubit.dart';
import '../mock_backend/mock_ride_server.dart';
import '../mock_backend/simulation_panel.dart';
import 'connectivity_cubit.dart';
import 'di/injection.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class HailApp extends StatefulWidget {
  const HailApp({super.key});

  @override
  State<HailApp> createState() => _HailAppState();
}

class _HailAppState extends State<HailApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  late final AppStartCubit _appStart = getIt<AppStartCubit>()..start();
  late final ActiveRideBloc _activeRide = getIt<ActiveRideBloc>();
  late final _router = createRouter(
    appStart: _appStart,
    activeRide: _activeRide,
    navigatorKey: _navigatorKey,
  );
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onStateChange: (state) {
      if (state == AppLifecycleState.paused) {
        _activeRide.add(const ActiveRideAppLifecycleChanged(inForeground: false));
      } else if (state == AppLifecycleState.resumed) {
        _activeRide.add(const ActiveRideAppLifecycleChanged(inForeground: true));
      }
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final useMock = getIt<AppConfig>().useMockBackend;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _appStart),
        BlocProvider.value(value: _activeRide),
        BlocProvider.value(value: getIt<BookingBloc>()),
        BlocProvider.value(value: getIt<ConnectivityCubit>()),
      ],
      child: MaterialApp.router(
        title: 'Hail',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: _router,
        scaffoldMessengerKey: _messengerKey,
        builder: (context, child) => _AppShell(
          messengerKey: _messengerKey,
          navigatorKey: _navigatorKey,
          server: useMock ? getIt<MockRideServer>() : null,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({
    required this.child,
    required this.messengerKey,
    required this.navigatorKey,
    required this.server,
  });

  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messengerKey;
  final GlobalKey<NavigatorState> navigatorKey;
  final MockRideServer? server;

  @override
  Widget build(BuildContext context) {
    final online = context.select((ConnectivityCubit c) => c.state);

    return BlocListener<ActiveRideBloc, ActiveRideState>(
      listenWhen: (prev, curr) => curr.notice != null && prev.notice != curr.notice,
      listener: (context, state) {
        final notice = state.notice!;
        messengerKey.currentState
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(notice.message),
            backgroundColor: notice.isError ? AppColors.danger : AppColors.ink,
          ));
        context.read<ActiveRideBloc>().add(const ActiveRideNoticeConsumed());
      },
      child: Stack(
        children: [
          Column(
            children: [
              if (!online) const _OfflineBar(),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: !online,
                  child: child,
                ),
              ),
            ],
          ),
          if (server != null)
            SimulationTab(
              onOpen: () {
                final ctx = navigatorKey.currentContext;
                if (ctx != null) showSimulationPanel(ctx, server!);
              },
            ),
        ],
      ),
    );
  }
}

class _OfflineBar extends StatelessWidget {
  const _OfflineBar();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  "You're offline. We'll reconnect automatically.",
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
