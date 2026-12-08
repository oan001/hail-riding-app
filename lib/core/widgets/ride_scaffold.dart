import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import 'app_buttons.dart';

/// Map + panel layout used by every booking and ride screen. Phones stack the
/// panel under the map; tablets and landscape put it beside the map.
class RideScaffold extends StatelessWidget {
  const RideScaffold({
    super.key,
    required this.map,
    required this.panel,
    this.onBack,
    this.mapBanner,
    this.mapActions = const [],
    this.bottomAction,
  });

  final Widget map;
  final Widget panel;
  final VoidCallback? onBack;
  final Widget? mapBanner;
  final List<Widget> mapActions;

  /// Pinned below the scrollable panel content so the primary action is
  /// always reachable.
  final Widget? bottomAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mapBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= AppBreakpoints.wide;
          final mapArea = Stack(
            children: [
              Positioned.fill(child: map),
              SafeArea(
                bottom: false,
                right: !wide,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (onBack != null)
                            CircleIconButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Back',
                              onPressed: onBack!,
                            ),
                          const Spacer(),
                          ...mapActions,
                        ],
                      ),
                      if (mapBanner != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        mapBanner!,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );

          if (wide) {
            return Row(
              children: [
                Expanded(child: mapArea),
                SizedBox(
                  width: (constraints.maxWidth * 0.4).clamp(360, 460),
                  child: _Panel(wide: true, bottomAction: bottomAction, child: panel),
                ),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: mapArea),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.68),
                child: _Panel(wide: false, bottomAction: bottomAction, child: panel),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.wide, required this.child, this.bottomAction});

  final bool wide;
  final Widget child;
  final Widget? bottomAction;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: wide
            ? null
            : const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        boxShadow: const [
          BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: wide,
        left: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.lg,
                ),
                child: child,
              ),
            ),
            if (bottomAction != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.md,
                ),
                child: bottomAction,
              ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Keep',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: destructive ? AppColors.danger : null,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
