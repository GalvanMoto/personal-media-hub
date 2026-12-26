import 'package:dio/dio.dart';

import '../constants/app_constants.dart';
import '../logging/app_logger.dart';

/// Base Dio HTTP client configured with conservative timeouts and safe logging
/// (strips Authorization headers so secrets never leak to logs).
Dio createBaseDioClient(AppLogger logger) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: AppConstants.connectTimeout,
      receiveTimeout: AppConstants.receiveTimeout,
      sendTimeout: AppConstants.sendTimeout,
      headers: const <String, String>{
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        logger.debug('HTTP -> ${options.method} ${options.uri.host}${options.uri.path}');
        handler.next(options);
      },
      onError: (error, handler) {
        logger.warn(
          'HTTP <- ${error.response?.statusCode ?? 'ERR'} '
          '${error.requestOptions.uri.host}${error.requestOptions.uri.path}',
        );
        handler.next(error);
      },
    ),
  );

  return dio;
}
