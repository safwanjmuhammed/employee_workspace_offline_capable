import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../config/app_config.dart';
import 'api_exception.dart';
import 'api_service_interceptor.dart';
import 'interface/api_service_interface.dart';

/// Concrete [IApiService] backed by [Dio] with unified timeout handling and
/// [ApiException] error normalization.
class DioApiService implements IApiService {
  /// Creates a [DioApiService] configured with [baseUrl] or an injected [dio]
  /// client (useful for testing with a custom [HttpClientAdapter]).
  DioApiService({String? baseUrl, Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? AppConfig.baseUrl,
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    if (dio == null) {
      _dio.interceptors.add(const DioServiceInterceptor());
    }
  }

  final Dio _dio;

  /// Exposes the underlying [Dio] client.
  Dio get dio => _dio;

  Future<Response<dynamic>> _request(
    String path, {
    required String method,
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    bool loader = true,
    Options? options,
  }) async {
    try {
      final mergedOptions = (options ?? Options()).copyWith(method: method);
      return await _dio.request<dynamic>(
        path,
        data: data,
        options: mergedOptions,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
    } on DioException catch (err) {
      if (kDebugMode) {
        debugPrint(
          '[HTTP ERROR] ${err.type} ${err.response?.statusCode}: ${err.message}',
        );
      }
      throw ApiException.fromDioException(err);
    } on ApiException {
      rethrow;
    } catch (err) {
      throw ApiException(
        kind: ApiErrorKind.unknown,
        message: err.toString(),
      );
    }
  }

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool loader = true,
    CancelToken? cancelToken,
    Options? options,
  }) =>
      _request(
        path,
        method: IApiService.GET,
        queryParameters: queryParameters,
        loader: loader,
        cancelToken: cancelToken,
        options: options,
      );

  @override
  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool loader = true,
    CancelToken? cancelToken,
    Options? options,
  }) =>
      _request(
        path,
        method: IApiService.POST,
        data: data,
        queryParameters: queryParameters,
        loader: loader,
        cancelToken: cancelToken,
        options: options,
      );

  @override
  Future<Response<dynamic>> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool loader = true,
    CancelToken? cancelToken,
    Options? options,
  }) =>
      _request(
        path,
        method: IApiService.PUT,
        data: data,
        queryParameters: queryParameters,
        loader: loader,
        cancelToken: cancelToken,
        options: options,
      );

  @override
  Future<Response<dynamic>> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool loader = true,
    CancelToken? cancelToken,
    Options? options,
  }) =>
      _request(
        path,
        method: IApiService.PATCH,
        data: data,
        queryParameters: queryParameters,
        loader: loader,
        cancelToken: cancelToken,
        options: options,
      );

  @override
  Future<Response<dynamic>> fileUpload(
    String path, {
    required FormData data,
    String method = IApiService.PUT,
    Map<String, dynamic>? queryParameters,
    bool loader = true,
    CancelToken? cancelToken,
    Options? options,
  }) =>
      _request(
        path,
        method: method,
        data: data,
        queryParameters: queryParameters,
        loader: loader,
        cancelToken: cancelToken,
        options: options,
      );

  @override
  Future<Response<dynamic>> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    Object? data,
    bool loader = true,
    CancelToken? cancelToken,
    Options? options,
  }) =>
      _request(
        path,
        data: data,
        method: IApiService.DELETE,
        queryParameters: queryParameters,
        loader: loader,
        cancelToken: cancelToken,
        options: options,
      );
}
