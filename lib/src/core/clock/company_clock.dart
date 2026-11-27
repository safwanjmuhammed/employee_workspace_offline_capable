import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Clock abstraction operating in the organization's configured timezone.
///
/// Injecting [CompanyClock] decouples business rules from the device's local
/// timezone and allows tests to supply deterministic instants.
abstract interface class CompanyClock {
  /// Returns the current instant in UTC.
  DateTime nowUtc();

  /// Returns the current wall-clock time in [timezoneName].
  DateTime nowInCompanyTz();

  /// Returns today's workday date formatted as `yyyy-MM-dd` in [timezoneName].
  String todayWorkDate();

  /// Converts a UTC instant to its workday date (`yyyy-MM-dd`) in
  /// [timezoneName].
  String toWorkDate(DateTime utcInstant);

  /// Converts [utcInstant] into [timezoneName].
  DateTime toCompanyTz(DateTime utcInstant);

  /// The IANA timezone name (e.g. `Asia/Kolkata`).
  String get timezoneName;
}

/// Production [CompanyClock] backed by the IANA timezone database.
class SystemCompanyClock implements CompanyClock {
  /// Creates a clock for [timezoneName] with an optional [nowProvider] for
  /// deterministic testing.
  SystemCompanyClock({
    required this.timezoneName,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? (() => DateTime.now().toUtc()) {
    ensureTimezoneInitialized();
    _location = tz.getLocation(timezoneName);
  }

  static bool _initialized = false;

  /// Loads the bundled IANA timezone database once per isolate.
  static void ensureTimezoneInitialized() {
    if (!_initialized) {
      tz_data.initializeTimeZones();
      _initialized = true;
    }
  }

  @override
  final String timezoneName;
  final DateTime Function() _nowProvider;
  late final tz.Location _location;

  @override
  DateTime nowUtc() => _nowProvider().toUtc();

  @override
  DateTime nowInCompanyTz() => tz.TZDateTime.from(nowUtc(), _location);

  @override
  DateTime toCompanyTz(DateTime utcInstant) =>
      tz.TZDateTime.from(utcInstant.toUtc(), _location);

  @override
  String todayWorkDate() => DateFormat('yyyy-MM-dd').format(nowInCompanyTz());

  @override
  String toWorkDate(DateTime utcInstant) =>
      DateFormat('yyyy-MM-dd').format(toCompanyTz(utcInstant));
}
