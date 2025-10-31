import 'package:flutter/foundation.dart';
import 'package:fuetime_app/config/app_config.dart';

enum LogLevel {
  debug,
  info,
  warning,
  error,
  critical,
}

class AppLogger {
  static const String _tag = 'FueTime';

  /// Log a debug message
  static void debug(String message, {String? tag, Object? data}) {
    if (AppConfig.enableDebugLogging) {
      _log(LogLevel.debug, message, tag: tag ?? _tag, data: data);
    }
  }

  /// Log an info message
  static void info(String message, {String? tag, Object? data}) {
    _log(LogLevel.info, message, tag: tag ?? _tag, data: data);
  }

  /// Log a warning message
  static void warning(String message, {String? tag, Object? data}) {
    _log(LogLevel.warning, message, tag: tag ?? _tag, data: data);
  }

  /// Log an error message
  static void error(String message, {String? tag, Object? error, StackTrace? stackTrace}) {
    _log(LogLevel.error, message, tag: tag ?? _tag, error: error, stackTrace: stackTrace);
  }

  /// Log a critical message
  static void critical(String message, {String? tag, Object? error, StackTrace? stackTrace}) {
    _log(LogLevel.critical, message, tag: tag ?? _tag, error: error, stackTrace: stackTrace);
  }

  /// Log an API request
  static void apiRequest(String method, String url, {Map<String, dynamic>? headers, Object? body}) {
    if (AppConfig.logApiRequests) {
      final logData = {
        'method': method,
        'url': url,
        if (headers != null && AppConfig.logSensitiveData) 'headers': headers,
        if (body != null && AppConfig.logSensitiveData) 'body': body,
      };
      _log(LogLevel.debug, 'API Request: $method $url', tag: 'API', data: logData);
    }
  }

  /// Log an API response
  static void apiResponse(String method, String url, int statusCode, {Object? responseBody, Duration? duration}) {
    if (AppConfig.logApiResponses) {
      final logData = {
        'method': method,
        'url': url,
        'status_code': statusCode,
        'duration_ms': duration?.inMilliseconds,
        if (responseBody != null && AppConfig.logSensitiveData) 'response': responseBody,
      };
      _log(LogLevel.debug, 'API Response: $statusCode ${duration != null ? '(${duration.inMilliseconds}ms)' : ''}', tag: 'API', data: logData);
    }
  }

  /// Log authentication events
  static void authEvent(String event, {Map<String, dynamic>? data}) {
    _log(LogLevel.info, 'Auth Event: $event', tag: 'AUTH', data: data);
  }

  /// Log user actions
  static void userAction(String action, {Map<String, dynamic>? parameters}) {
    if (AppConfig.enableAnalytics) {
      _log(LogLevel.info, 'User Action: $action', tag: 'USER', data: parameters);
    }
  }

  /// Log performance metrics
  static void performance(String operation, Duration duration, {Map<String, dynamic>? metadata}) {
    final logData = {
      'operation': operation,
      'duration_ms': duration.inMilliseconds,
      'duration_seconds': duration.inSeconds,
      ...?metadata,
    };
    _log(LogLevel.debug, 'Performance: $operation completed in ${duration.inMilliseconds}ms', tag: 'PERF', data: logData);
  }

  static void _log(LogLevel level, String message,
      {String? tag, Object? data, Object? error, StackTrace? stackTrace}) {

    // Only log if the level meets the minimum threshold
    if (!_shouldLog(level)) return;

    final timestamp = DateTime.now().toIso8601String();
    final levelStr = _getLevelString(level);

    String logMessage = '[$timestamp] $levelStr [$tag] $message';

    // Add error information if provided
    if (error != null) {
      logMessage += '\nError: $error';
    }

    if (stackTrace != null) {
      logMessage += '\nStackTrace: $stackTrace';
    }

    // Add data if provided (but avoid logging sensitive data in production)
    if (data != null && (AppConfig.logSensitiveData || !_isSensitiveData(data))) {
      logMessage += '\nData: $data';
    }

    // Use appropriate logging method based on platform
    if (kReleaseMode) {
      // In release mode, use print for important logs only
      if (level.index >= LogLevel.warning.index) {
        print(logMessage);
      }
    } else {
      // In debug mode, use debugPrint for all logs
      debugPrint(logMessage);
    }

    // Also send critical errors to crash reporting if enabled
    if (level == LogLevel.critical && AppConfig.enableCrashReporting) {
      _reportToCrashlytics(error, stackTrace, message);
    }
  }

  static bool _shouldLog(LogLevel level) {
    switch (AppConfig.isProduction) {
      case true:
        return level.index >= LogLevel.warning.index;
      case false:
        return AppConfig.enableDebugLogging || level.index >= LogLevel.info.index;
      default:
        return true;
    }
  }

  static String _getLevelString(LogLevel level) {
    switch (level) {
      case LogLevel.debug:
        return 'DEBUG';
      case LogLevel.info:
        return 'INFO';
      case LogLevel.warning:
        return 'WARN';
      case LogLevel.error:
        return 'ERROR';
      case LogLevel.critical:
        return 'CRITICAL';
    }
  }

  static bool _isSensitiveData(Object data) {
    // Check if data contains potentially sensitive information
    final dataString = data.toString().toLowerCase();
    return dataString.contains('password') ||
           dataString.contains('token') ||
           dataString.contains('authorization') ||
           dataString.contains('bearer');
  }

  static void _reportToCrashlytics(Object? error, StackTrace? stackTrace, String message) {
    // Integration point for crash reporting service (e.g., Firebase Crashlytics)
    // This would be implemented when crash reporting is set up
    try {
      // Example: FirebaseCrashlytics.instance.recordError(error, stackTrace, reason: message);
    } catch (e) {
      // Silently fail if crash reporting is not available
    }
  }
}
