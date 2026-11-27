import 'dart:convert';
import 'dart:io';

/// Zero-dependency stateful reference REST server for ShiftSync.
///
/// Demonstrates genuine server-side `Idempotency-Key` replay (`200`),
/// duplicate-day conflict rejection (`409`), and state-machine validation
/// (`422`) without requiring Docker or external runtimes.
///
/// Run from repository root:
/// ```sh
/// dart run server/bin/server.dart
/// ```
Future<void> main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final backend = _ShiftSyncBackend();

  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln(
    'ShiftSync reference server listening on http://localhost:${server.port}',
  );

  await for (final request in server) {
    await backend.handle(request);
  }
}

class _ShiftSyncBackend {
  final Map<String, Map<String, dynamic>> _idempotencyCache = {};
  final Map<String, Map<String, dynamic>> _recordsByDate = {
    '2026-11-26': {
      'date': '2026-11-26',
      'checkInAt': '2026-11-26T03:32:00Z',
      'checkOutAt': '2026-11-26T12:41:00Z',
    },
    '2026-11-25': {
      'date': '2026-11-25',
      'checkInAt': '2026-11-25T03:45:00Z',
      'checkOutAt': '2026-11-25T12:30:00Z',
    },
    '2026-11-24': {
      'date': '2026-11-24',
      'checkInAt': '2026-11-24T03:28:00Z',
      'checkOutAt': '2026-11-24T12:05:00Z',
    },
    '2026-11-23': {
      'date': '2026-11-23',
      'checkInAt': '2026-11-23T03:50:00Z',
      'checkOutAt': '2026-11-23T12:52:00Z',
    },
    '2026-11-20': {
      'date': '2026-11-20',
      'checkInAt': '2026-11-20T03:39:00Z',
      'checkOutAt': '2026-11-20T12:20:00Z',
    },
  };

  static const Map<String, dynamic> _employeeProfile = {
    'id': 'EMP-1024',
    'name': 'Jacob Mathew',
    'department': 'Engineering',
    'designation': 'Software Engineer',
    'company': {
      'name': 'ShiftSync Labs',
      'timezone': 'Asia/Kolkata',
    },
    'office': {
      'name': 'ShiftSync HQ',
      'latitude': 10.0101,
      'longitude': 76.3637,
      'radiusMeters': 200,
    },
  };

  Future<void> handle(HttpRequest req) async {
    final path = req.uri.path;
    final method = req.method.toUpperCase();
    stdout.writeln('[${DateTime.now().toUtc().toIso8601String()}] $method $path');

    if (method == 'GET' && path == '/health') {
      return _sendJson(req.response, HttpStatus.ok, {'status': 'ok'});
    }

    if (method == 'GET' && path == '/employee/me') {
      return _sendJson(req.response, HttpStatus.ok, _employeeProfile);
    }

    if (method == 'GET' && path == '/attendance') {
      final sorted = _recordsByDate.values.toList()
        ..sort(
          (a, b) => (b['date'] as String).compareTo(a['date'] as String),
        );
      return _sendJson(req.response, HttpStatus.ok, {'records': sorted});
    }

    if (method == 'POST' && path == '/attendance/events') {
      return _handleAttendanceEvent(req);
    }

    return _sendJson(req.response, HttpStatus.notFound, {
      'code': 'NOT_FOUND',
      'message': 'Unknown endpoint: $method $path',
    });
  }

  Future<void> _handleAttendanceEvent(HttpRequest req) async {
    final rawBody = await utf8.decoder.bind(req).join();
    final Map<String, dynamic> body;
    try {
      body = jsonDecode(rawBody) as Map<String, dynamic>;
    } catch (_) {
      return _sendJson(req.response, HttpStatus.badRequest, {
        'code': 'INVALID_JSON',
        'message': 'Request body must be valid JSON.',
      });
    }

    final eventId =
        req.headers.value('idempotency-key') ?? body['eventId']?.toString();
    final type = body['type']?.toString();
    final workDate = body['workDate']?.toString();
    final occurredAt = body['occurredAt']?.toString();

    if (eventId == null ||
        eventId.isEmpty ||
        type == null ||
        workDate == null ||
        occurredAt == null) {
      return _sendJson(req.response, HttpStatus.unprocessableEntity, {
        'code': 'VALIDATION_FAILED',
        'message': 'eventId, type, workDate, and occurredAt are required.',
      });
    }

    // Idempotent replay: identical Idempotency-Key returns 200 without duplicating.
    final prior = _idempotencyCache[eventId];
    if (prior != null) {
      return _sendJson(req.response, HttpStatus.ok, {
        ...prior,
        'replayed': true,
      });
    }

    final existing = _recordsByDate[workDate];
    if (type == 'check_in') {
      if (existing != null && existing['checkInAt'] != null) {
        return _sendJson(req.response, HttpStatus.conflict, {
          'code': 'ATTENDANCE_EXISTS',
          'message': 'Check-in for $workDate is already recorded on the server.',
        });
      }
      _recordsByDate[workDate] = {
        'date': workDate,
        'checkInAt': occurredAt,
        'checkOutAt': existing?['checkOutAt'],
      };
    } else if (type == 'check_out') {
      if (existing == null || existing['checkInAt'] == null) {
        return _sendJson(req.response, HttpStatus.unprocessableEntity, {
          'code': 'CHECK_IN_REQUIRED',
          'message': 'Cannot check out before checking in for $workDate.',
        });
      }
      if (existing['checkOutAt'] != null) {
        return _sendJson(req.response, HttpStatus.conflict, {
          'code': 'ATTENDANCE_EXISTS',
          'message':
              'Check-out for $workDate is already recorded on the server.',
        });
      }
      _recordsByDate[workDate] = {
        'date': workDate,
        'checkInAt': existing['checkInAt'],
        'checkOutAt': occurredAt,
      };
    } else {
      return _sendJson(req.response, HttpStatus.unprocessableEntity, {
        'code': 'INVALID_EVENT_TYPE',
        'message': 'Unsupported event type: $type',
      });
    }

    final receipt = {
      'status': 'accepted',
      'replayed': false,
      'serverEventId': eventId,
      'receivedAt': DateTime.now().toUtc().toIso8601String(),
    };
    _idempotencyCache[eventId] = receipt;
    return _sendJson(req.response, HttpStatus.created, receipt);
  }

  Future<void> _sendJson(
    HttpResponse response,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }
}
