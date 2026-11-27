import 'package:intl/intl.dart';

import '../clock/company_clock.dart';

/// Shared date, time, and shift duration formatting utilities.
///
/// Centralizes formatting in company timezone so presentation widgets never
/// duplicate [DateFormat] or duration math.
abstract final class DateTimeFormatter {
  static final DateFormat _time12h = DateFormat('hh:mm a');
  static final DateFormat _time24h = DateFormat('HH:mm');
  static final DateFormat _dateTime = DateFormat('yyyy-MM-dd hh:mm a');

  /// Formats a nullable UTC instant as `hh:mm a` in [clock]'s company timezone,
  /// or returns `'--:--'` when `null`.
  static String formatTime(DateTime? utc, CompanyClock clock) {
    if (utc == null) return '--:--';
    return _time12h.format(clock.toCompanyTz(utc));
  }

  /// Formats a nullable UTC instant as `HH:mm` in [clock]'s company timezone,
  /// or returns `'--:--'` when `null`.
  static String formatShortTime24(DateTime? utc, CompanyClock clock) {
    if (utc == null) return '--:--';
    return _time24h.format(clock.toCompanyTz(utc));
  }

  /// Formats a UTC instant as `yyyy-MM-dd hh:mm a` in [clock]'s timezone.
  static String formatDateTime(DateTime utc, CompanyClock clock) {
    return _dateTime.format(clock.toCompanyTz(utc));
  }

  /// Formats a shift [Duration] as `HH:MM:SS` for live elapsed displays.
  static String formatElapsed(Duration? duration) {
    if (duration == null) return '00:00:00';
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Formats a [Duration] compactly as `Xh Ym` for summary cards.
  static String formatHoursMinutes(Duration? duration) {
    if (duration == null || duration == Duration.zero) return '0h 0m';
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    return '${hours}h ${minutes}m';
  }
}
