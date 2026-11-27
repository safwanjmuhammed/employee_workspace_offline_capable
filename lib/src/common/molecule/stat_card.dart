import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../atom/app_card.dart';

/// Compact summary tile showing an icon, short label, and bold numeric value.
class StatCard extends StatelessWidget {
  /// Creates a [StatCard].
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.accentColor,
  });

  /// Leading indicator icon.
  final IconData icon;

  /// Descriptive metric caption.
  final String label;

  /// Formatted primary metric value.
  final String value;

  /// Optional custom foreground tint for [icon].
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: accentColor ?? c.accent),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
