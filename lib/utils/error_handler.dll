import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fuetime_app/utils/logger.dart';
import 'package:http/http.dart' as http;

enum ErrorType {
  network,
  server,
  authentication,
  validation,
  permission,
  rateLimit,
  unknown,
}

class AppError {
  final String message;
  final ErrorType type;
  final int? statusCode;
  final String? code;
  final Map<String, dynamic>? details;

  const AppError({
    required this.message,
    required this.type,
    this.statusCode,
    this.code,
    this.details,
  });

  factory AppError.fromException(dynamic error, {StackTrace? stackTrace}) {
    try {
      AppLogger.error('AppError.fromException', error: error, stackTrace: stackTrace);

      if (error is AppError) {
        return error;
      }

      // Handle http package exceptions
      if (error is http.ClientException) {
        return AppError(
          message: 'Network request failed: ${error.message}',
          type: ErrorType.network,
          details: {'uri': error.uri?.toString(), 'original_error': error.toString()},
        );
      }

      if (error is SocketException) {
        return AppError(
          message: 'No internet connection. Please check your network and try again.',
          type: ErrorType.network,
          details: {'original_error': error.toString()},
        );
      }

      if (error is HttpException) {
        return AppError(
          message: 'Request failed. Please try again.',
          type: ErrorType.network,
          details: {'original_error': error.toString()},
        );
      }

      if (error is FormatException) {
        return AppError(
          message: 'Invalid data format received from server.',
          type: ErrorType.server,
          details: {'original_error': error.toString()},
        );
      }

      // Handle string errors
      if (error is String) {
        return _parseStringError(error);
      }

      return AppError(
        message: error.toString().replaceFirst('Exception: ', ''),
        type: ErrorType.unknown,
        details: {'original_error': error.toString()},
      );
    } catch (e) {
      AppLogger.error('Error in AppError.fromException', error: e);
      return const AppError(
        message: 'An unknown error occurred',
        type: ErrorType.unknown,
      );
    }
  }

  static AppError _parseStringError(String message) {
    final lowerMessage = message.toLowerCase();

    if (lowerMessage.contains('network') || lowerMessage.contains('connection')) {
      return AppError(
        message: 'Network error. Please check your connection.',
        type: ErrorType.network,
      );
    }

    if (lowerMessage.contains('unauthorized') || 
        lowerMessage.contains('invalid token') || 
        lowerMessage.contains('session expired')) {
      return AppError(
        message: 'Your session has expired. Please log in again.',
        type: ErrorType.authentication,
      );
    }

    if (lowerMessage.contains('forbidden') || lowerMessage.contains('permission')) {
      return AppError(
        message: 'You don\'t have permission to perform this action.',
        type: ErrorType.permission,
      );
    }

    if (lowerMessage.contains('rate limit') || lowerMessage.contains('too many requests')) {
      return AppError(
        message: 'Too many requests. Please wait a moment and try again.',
        type: ErrorType.rateLimit,
      );
    }

    return AppError(
      message: message,
      type: ErrorType.unknown,
    );
  }

  factory AppError.fromApiResponse(dynamic response, {int? statusCode}) {
    if (response == null) {
      return const AppError(
        message: 'No response from server',
        type: ErrorType.server,
      );
    }

    String message = 'An error occurred';
    String? code;
    Map<String, dynamic>? details;

    if (response is Map) {
      message = (response['message'] ?? response['error'] ?? 'An error occurred').toString();
      code = response['code']?.toString();
      details = Map<String, dynamic>.from(response);
    } else if (response is String) {
      message = response;
    }

    ErrorType type = _determineErrorTypeFromStatusCode(statusCode);

    return AppError(
      message: message,
      type: type,
      statusCode: statusCode,
      code: code,
      details: details,
    );
  }

  static ErrorType _determineErrorTypeFromStatusCode(int? statusCode) {
    if (statusCode == null) return ErrorType.unknown;
    
    if (statusCode >= 500) return ErrorType.server;
    if (statusCode == 401) return ErrorType.authentication;
    if (statusCode == 403) return ErrorType.permission;
    if (statusCode == 429) return ErrorType.rateLimit;
    if (statusCode == 400) return ErrorType.validation;
    
    return ErrorType.unknown;
  }

  String get userFriendlyMessage {
    switch (type) {
      case ErrorType.network:
        return 'No internet connection. Please check your network and try again.';
      case ErrorType.server:
        return 'Server is temporarily unavailable. Please try again later.';
      case ErrorType.authentication:
        return 'Your session has expired. Please log in again.';
      case ErrorType.validation:
        return message;
      case ErrorType.permission:
        return 'You don\'t have permission to perform this action.';
      case ErrorType.rateLimit:
        return 'Too many requests. Please wait a moment and try again.';
      case ErrorType.unknown:
      default:
        return 'Something went wrong. Please try again.';
    }
  }

  bool get isRetryable {
    switch (type) {
      case ErrorType.network:
      case ErrorType.server:
      case ErrorType.rateLimit:
        return true;
      case ErrorType.authentication:
      case ErrorType.validation:
      case ErrorType.permission:
      case ErrorType.unknown:
        return false;
    }
  }
}

class ErrorHandler {
  static void showErrorSnackBar(BuildContext context, AppError error, {VoidCallback? onRetry}) {
    if (!context.mounted) return;
    
    final message = error.userFriendlyMessage;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _getErrorColor(error.type),
        action: error.isRetryable && onRetry != null
            ? SnackBarAction(
                label: 'Retry',
                onPressed: onRetry,
                textColor: Colors.white,
              )
            : null,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  static void showErrorDialog(
    BuildContext context, 
    AppError error, {
    VoidCallback? onRetry, 
    VoidCallback? onDismiss,
  }) {
    if (!context.mounted) return;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_getErrorTitle(error.type)),
        content: Text(error.userFriendlyMessage),
        actions: [
          if (onDismiss != null)
            TextButton(
              onPressed: onDismiss,
              child: const Text('OK'),
            ),
          if (error.isRetryable && onRetry != null)
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  static String _getErrorTitle(ErrorType type) {
    switch (type) {
      case ErrorType.network:
        return 'Connection Error';
      case ErrorType.server:
        return 'Server Error';
      case ErrorType.authentication:
        return 'Authentication Required';
      case ErrorType.validation:
        return 'Invalid Input';
      case ErrorType.permission:
        return 'Access Denied';
      case ErrorType.rateLimit:
        return 'Too Many Requests';
      case ErrorType.unknown:
      default:
        return 'Error';
    }
  }

  static Color _getErrorColor(ErrorType type) {
    switch (type) {
      case ErrorType.network:
        return Colors.orange;
      case ErrorType.server:
        return Colors.red;
      case ErrorType.authentication:
        return Colors.amber;
      case ErrorType.validation:
        return Colors.blue;
      case ErrorType.permission:
        return Colors.purple;
      case ErrorType.rateLimit:
        return Colors.teal;
      case ErrorType.unknown:
      default:
        return Colors.grey[300]!;
    }
  }

  static Future<T?> showRetryableError<T>({
    required BuildContext context,
    required AppError error,
    required Future<T?> Function() onRetry,
  }) async {
    if (!context.mounted) return null;
    
    return showDialog<T?>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(_getErrorTitle(error.type)),
        content: Text(error.userFriendlyMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                await onRetry();
              } catch (e) {
                // Error will be handled by the calling code
                rethrow;
              }
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
