import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../domain/place.dart';

class RouteSummary extends StatelessWidget {
  const RouteSummary({
    super.key,
    required this.pickup,
    required this.dropoff,
    this.onPickupTap,
    this.onDropoffTap,
  });

  final Place? pickup;
  final Place? dropoff;
  final VoidCallback? onPickupTap;
  final VoidCallback? onDropoffTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          _Stop(
            label: 'Pickup',
            place: pickup,
            placeholder: 'Set pickup',
            marker: const _Dot(color: AppColors.primary),
            onTap: onPickupTap,
          ),
          const Padding(
            padding: EdgeInsets.only(left: 44),
            child: Divider(),
          ),
          _Stop(
            label: 'Destination',
            place: dropoff,
            placeholder: 'Where to?',
            marker: const _Square(),
            onTap: onDropoffTap,
          ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.label,
    required this.place,
    required this.placeholder,
    required this.marker,
    this.onTap,
  });

  final String label;
  final Place? place;
  final String placeholder;
  final Widget marker;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            SizedBox(width: 16, child: Center(child: marker)),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.bodySmall),
                  Text(
                    place?.name ?? placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: place == null ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.3), width: 3),
        ),
      );
}

class _Square extends StatelessWidget {
  const _Square();

  @override
  Widget build(BuildContext context) =>
      Container(width: 11, height: 11, color: AppColors.ink);
}
