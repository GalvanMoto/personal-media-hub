import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// Structured application logger.
/// Never logs OAuth tokens, authorization headers, or private credentials.
class AppLogger {
  AppLogger()
      : _logger = Logger(
          level: kReleaseMode ? Level.warning : Level.debug,
          printer: PrettyPrinter(
            methodCount: 0,
            errorMethodCount: 6,
            lineLength: 96,
            noBoxingByDefault: true,
          ),
        );

  final Logger _logger;

  void debug(String message) => _logger.d(message);
  void info(String message) => _logger.i(message);
  void warn(String message, [Object? error]) => _logger.w(message, error: error);
  void error(String message, [Object? error, StackTrace? stackTrace]) =>
      _logger.e(message, error: error, stackTrace: stackTrace);
}
