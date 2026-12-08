import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/fare_breakdown_view.dart';
import '../../domain/entities/fare_estimate.dart';

class RideCategoryTile extends StatelessWidget {
  const RideCategoryTile({
    super.key,
    required this.estimate,
    required this.selected,
    required this.onTap,
  });

  final FareEstimate estimate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category = estimate.category;
    return Semantics(
      selected: selected,
      button: true,
      child: Opacity(
        opacity: estimate.available ? 1 : 0.5,
        child: Material(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.06)
              : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: estimate.available ? onTap : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.background,
                    child: Icon(category.icon, color: AppColors.ink),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                category.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            const Icon(Icons.person_rounded, size: 14, color: AppColors.muted),
                            Text('${category.seats}', style: theme.textTheme.bodySmall),
                          ],
                        ),
                        Text(
                          estimate.available
                              ? '${formatEta(estimate.pickupEtaSeconds)} away · ${category.description}'
                              : 'Unavailable right now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    formatMoney(estimate.fare.total, currency: estimate.fare.currency),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
