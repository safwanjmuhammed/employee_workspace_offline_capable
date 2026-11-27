import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Lightweight debug logging interceptor for outgoing HTTP requests.
class DioServiceInterceptor extends Interceptor {
  /// Creates a [DioServiceInterceptor].
  const DioServiceInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint('[HTTP] ${options.method} ${options.baseUrl}${options.path}');
    }
    super.onRequest(options, handler);
  }
}
