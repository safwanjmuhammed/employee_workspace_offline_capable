import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../feature/attendance/domain/models/attendance.dart';
import '../atom/status_chip.dart';

/// Displays a labeled metric value (or custom [valueWidget]) with an optional
/// [syncStatus] chip underneath.
class MetricTile extends StatelessWidget {
  /// Creates a [MetricTile] displaying text [value].
  const MetricTile({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
    this.syncStatus,
  }) : assert(value != null || valueWidget != null);

  /// Upper muted caption.
  final String label;

  /// Formatted text value (ignored if [valueWidget] is provided).
  final String? value;

  /// Optional custom widget (e.g. live `ElapsedTimerText`).
  final Widget? valueWidget;

  /// Optional sync state pill rendered below the value.
  final SyncStatus? syncStatus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: c.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        valueWidget ??
            Text(
              value!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        if (syncStatus != null) ...[
          const SizedBox(height: AppSpacing.xs + 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: StatusChip.sync(syncStatus!),
          ),
        ],
      ],
    );
  }
}
