import 'package:flutter/material.dart';

import '../app/theme/app_theme.dart';
import 'mock_ride_server.dart';
import 'simulation_settings.dart';

class SimulationTab extends StatelessWidget {
  const SimulationTab({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 0,
      top: MediaQuery.sizeOf(context).height * 0.3,
      child: Material(
        color: AppColors.ink.withValues(alpha: 0.85),
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
        child: InkWell(
          onTap: onOpen,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Icon(Icons.science_outlined, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

Future<void> showSimulationPanel(BuildContext context, MockRideServer server) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SimulationPanel(server),
    );

class _SimulationPanel extends StatelessWidget {
  const _SimulationPanel(this.server);

  final MockRideServer server;

  SimulationSettings get s => server.settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) => ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xxl),
          children: [
            Text('Simulation', style: theme.textTheme.titleLarge),
            Text(
              'Drive the mock backend into the edge cases from the brief.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            _toggle('No internet connection',
                'HTTP fails and the socket drops until switched off.',
                s.offline, (v) => s.update(() => s.offline = v)),
            _toggle('Pause driver GPS',
                'Location updates stop; the app flags them as delayed.',
                s.gpsPaused, (v) => s.update(() => s.gpsPaused = v)),
            _toggle('Driver cancels next ride',
                'The driver cancels on the way and the ride is re-matched.',
                s.driverCancelsNextRide,
                (v) => s.update(() => s.driverCancelsNextRide = v)),
            _toggle('No drivers for next ride',
                'The next search ends with "no drivers available".',
                s.noDriversNextRide, (v) => s.update(() => s.noDriversNextRide = v)),
            _toggle('Server outage', 'Every API call returns 503.',
                s.serverOutage, (v) => s.update(() => s.serverOutage = v)),
            _toggle('Malformed next response',
                'Next API response has an unexpected shape.',
                s.malformedNextResponse,
                (v) => s.update(() => s.malformedNextResponse = v)),
            const Divider(height: AppSpacing.xl),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: () => s.update(() => s.failNextRequests = 2),
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: Text(s.failNextRequests > 0
                      ? 'Failing next ${s.failNextRequests}'
                      : 'Fail next 2 requests'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    server.expireTokens();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Tokens expired. Next call refreshes the session.'),
                    ));
                  },
                  icon: const Icon(Icons.key_off_rounded, size: 18),
                  label: const Text('Expire auth token'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Network latency', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 350, label: Text('Normal')),
                ButtonSegment(value: 3000, label: Text('Slow')),
                ButtonSegment(value: 20000, label: Text('Timeout')),
              ],
              selected: {s.latency.inMilliseconds},
              onSelectionChanged: (v) =>
                  s.update(() => s.latency = Duration(milliseconds: v.first)),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Ride simulation speed', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 1, label: Text('1×')),
                ButtonSegment(value: 2, label: Text('2×')),
                ButtonSegment(value: 4, label: Text('4×')),
              ],
              selected: {s.speed},
              onSelectionChanged: (v) => s.update(() => s.speed = v.first),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggle(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) =>
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: Text(subtitle),
        value: value,
        onChanged: onChanged,
      );
}
