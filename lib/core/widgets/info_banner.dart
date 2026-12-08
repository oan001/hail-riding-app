import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

enum BannerKind { info, warning, error, success }

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.kind = BannerKind.info,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final BannerKind kind;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  (Color, Color, IconData) get _style => switch (kind) {
        BannerKind.info => (const Color(0xFFEFF6FF), AppColors.info, Icons.info_outline),
        BannerKind.warning => (const Color(0xFFFFF7E6), const Color(0xFFB45309), Icons.warning_amber_rounded),
        BannerKind.error => (const Color(0xFFFEF2F2), AppColors.danger, Icons.error_outline),
        BannerKind.success => (const Color(0xFFECFDF5), AppColors.primaryDark, Icons.check_circle_outline),
      };

  @override
  Widget build(BuildContext context) {
    final (background, foreground, defaultIcon) = _style;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon ?? defaultIcon, color: foreground, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: foreground, fontWeight: FontWeight.w500),
            ),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: foreground),
              child: Text(actionLabel ?? 'Retry'),
            ),
        ],
      ),
    );
  }
}
