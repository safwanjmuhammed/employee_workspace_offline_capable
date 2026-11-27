import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/clock/company_clock.dart';
import '../../core/utils/date_time_formatter.dart';

/// Displays a shift's elapsed duration with tabular figures (`HH:MM:SS`).
///
/// Isolates the 1-second [Timer] inside this leaf widget so only the timer
/// text repaints while checked in rather than rebuilding the full dashboard.
class ElapsedTimerText extends StatefulWidget {
  /// Creates an [ElapsedTimerText].
  const ElapsedTimerText({
    super.key,
    required this.clock,
    required this.checkInAtUtc,
    required this.checkOutAtUtc,
    this.style,
  });

  /// Company clock used to compute live elapsed time.
  final CompanyClock clock;

  /// Check-in UTC timestamp, or `null` if not yet checked in.
  final DateTime? checkInAtUtc;

  /// Check-out UTC timestamp, or `null` while the shift is active.
  final DateTime? checkOutAtUtc;

  /// Optional text style; tabular figures are automatically applied.
  final TextStyle? style;

  @override
  State<ElapsedTimerText> createState() => _ElapsedTimerTextState();
}

class _ElapsedTimerTextState extends State<ElapsedTimerText> {
  Timer? _timer;

  bool get _shouldTick =>
      widget.checkInAtUtc != null && widget.checkOutAtUtc == null;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant ElapsedTimerText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checkInAtUtc != widget.checkInAtUtc ||
        oldWidget.checkOutAtUtc != widget.checkOutAtUtc) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (_shouldTick) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Duration? elapsed;
    if (widget.checkInAtUtc != null) {
      final end = widget.checkOutAtUtc ?? widget.clock.nowUtc();
      final diff = end.difference(widget.checkInAtUtc!);
      elapsed = diff.isNegative ? Duration.zero : diff;
    }

    final baseStyle = widget.style ?? Theme.of(context).textTheme.titleSmall;
    return Text(
      DateTimeFormatter.formatElapsed(elapsed),
      style: baseStyle?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
