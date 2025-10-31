import 'dart:async';
import 'dart:io';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter/foundation.dart';
import 'package:fuetime_app/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart' as connectivity_plus;

class WebSocketService {
  WebSocketChannel? _channel;
  final StreamController<String> _streamController = StreamController.broadcast();
  bool _isConnected = false;
  String? _currentUrl;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int maxReconnectAttempts = 5;
  static const Duration initialReconnectDelay = Duration(seconds: 2);
  static const Duration maxReconnectDelay = Duration(seconds: 30);

  Stream<String> get messageStream => _streamController.stream;
  bool get isConnected => _isConnected;

  // Singleton pattern
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;
  WebSocketService._internal();

  Future<void> connect(String path) async {
    try {
      // Ensure path starts with a forward slash
      final normalizedPath = path.startsWith('/') ? path : '/$path';
      
      // Store just the path, we'll combine it with base URL in _connectInternal
      _currentUrl = normalizedPath;
      
      debugPrint('🔄 Preparing WebSocket connection for path: $normalizedPath');
      
      if (_isConnected) {
        debugPrint('ℹ️ Already connected to WebSocket, reconnecting...');
        await disconnect();
      }
      
      _cancelReconnect();
      await _connectInternal();
    } catch (e) {
      debugPrint('❌ Error in WebSocket connection setup: $e');
      _scheduleReconnect();
      rethrow;
    }
  }

  String? _currentToken;

  Future<void> _connectInternal() async {
    try {
      // Check network connectivity first
      try {
        final connectivityResult = await connectivity_plus.Connectivity().checkConnectivity();
        if (connectivityResult == connectivity_plus.ConnectivityResult.none) {
          debugPrint('📵 No network connection available');
          _scheduleReconnect();
          return;
        }
      } catch (e) {
        debugPrint('⚠️ Error checking connectivity: $e');
        // Continue with connection attempt even if connectivity check fails
      }

      // Close existing connection if any
      await disconnect();

      if (_currentUrl == null) {
        throw Exception('WebSocket URL is not set');
      }
      
      // Get the auth token
      final prefs = await SharedPreferences.getInstance();
      _currentToken = prefs.getString('token');
      
      if (_currentToken == null || _currentToken!.isEmpty) {
        throw Exception('No authentication token found');
      }
      
      // Get the base WebSocket URL from AppConfig
      final baseUrl = AppConfig.webSocketUrl;
      
      // Ensure base URL doesn't end with slash and path starts with slash
      final cleanBaseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
      final cleanPath = _currentUrl!.startsWith('/') ? _currentUrl! : '/$_currentUrl!';
      
      // Combine base URL with path
      final fullUrl = cleanBaseUrl + cleanPath;
      
      // Parse the URI and validate it
      final uri = Uri.parse(fullUrl);
      
      // Validate the URI scheme
      if (uri.scheme != 'ws' && uri.scheme != 'wss') {
        throw Exception('Invalid WebSocket scheme: ${uri.scheme}. Expected ws or wss');
      }
      
      debugPrint('🔌 WebSocket Connection Details:');
      debugPrint('   - Full URL: $fullUrl');
      debugPrint('   - Scheme: ${uri.scheme}');
      debugPrint('   - Host: ${uri.host}');
      debugPrint('   - Port: ${uri.port}');
      debugPrint('   - Path: ${uri.path}');
      debugPrint('   - Token: ${_currentToken != null ? '***${_currentToken!.substring(_currentToken!.length - 5)}' : 'null'}');
      
      debugPrint('🔌 Establishing WebSocket connection...');
      
      // Create the WebSocket connection with proper error handling
      try {
        _channel = IOWebSocketChannel.connect(
          uri,
          pingInterval: const Duration(seconds: 30),
          headers: {
            'Authorization': 'Bearer $_currentToken',
            'Origin': AppConfig.baseUrl,
            'Sec-WebSocket-Protocol': 'chat',
          },
        );
        
        debugPrint('✅ WebSocket connection established');

        // Set up the connection timeout
        await _channel!.ready.timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            throw TimeoutException('WebSocket connection timed out');
          },
        );

        _channel!.stream.listen(
          _handleMessage,
          onError: _handleError,
          onDone: _handleDone,
          cancelOnError: true,
        );

        _isConnected = true;
        _reconnectAttempts = 0;
        debugPrint('✅ WebSocket connected successfully to ${uri.host}');
        
      } on WebSocketChannelException catch (e) {
        throw Exception('WebSocket connection failed: ${e.message}');
      } on SocketException catch (e) {
        throw Exception('Network error: ${e.message}');
      } on TimeoutException catch (e) {
        throw Exception('Connection timeout: ${e.message}');
      } catch (e) {
        throw Exception('Failed to connect: $e');
      }
      
    } catch (e) {
      _isConnected = false;
      debugPrint('❌ WebSocket connection error: $e');
      _scheduleReconnect();
      rethrow;
    }
  }

  void _handleMessage(dynamic message) {
    if (message is String) {
      _streamController.add(message);
    } else if (message is List<int>) {
      _streamController.add(String.fromCharCodes(message));
    } else {
      debugPrint('⚠️ Received unknown message type: ${message.runtimeType}');
    }
  }

  void _handleError(Object error, [StackTrace? stackTrace]) {
    _isConnected = false;
    debugPrint('❌ WebSocket error: $error');
    if (stackTrace != null) {
      debugPrint(stackTrace.toString());
    }
    _streamController.addError(error, stackTrace);
    _scheduleReconnect();
  }

  void _handleDone() {
    _isConnected = false;
    _streamController.add('{"type":"connection_closed"}');
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_reconnectTimer != null) {
      debugPrint('⏭️ Reconnection already scheduled');
      return;
    }
    
    if (_reconnectAttempts >= maxReconnectAttempts) {
      debugPrint('⛔ Max reconnection attempts reached ($maxReconnectAttempts)');
      return;
    }

    _reconnectAttempts++;
    final delay = _calculateReconnectDelay();
    
    debugPrint('⏳ Scheduling reconnection attempt $_reconnectAttempts in ${delay.inSeconds} seconds...');
    
    _reconnectTimer = Timer(delay, () async {
      _reconnectTimer = null;
      if (!_isConnected) {
        try {
          await _connectInternal();
        } catch (e) {
          debugPrint('⚠️ Reconnection attempt $_reconnectAttempts failed: $e');
          if (_reconnectAttempts < maxReconnectAttempts) {
            _scheduleReconnect();
          }
        }
      }
    });
  }
  Duration _calculateReconnectDelay() {
    if (_reconnectAttempts == 0) return Duration.zero;
    
    final delay = initialReconnectDelay * (1 << (_reconnectAttempts - 1));
    return delay > maxReconnectDelay ? maxReconnectDelay : delay;
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  Future<void> sendMessage(String message) async {
    if (_channel == null || !_isConnected) {
      debugPrint('⚠️ Cannot send message: WebSocket is not connected');
      throw SocketException('WebSocket is not connected');
    }

    try {
      _channel!.sink.add(message);
    } catch (e) {
      _isConnected = false;
      debugPrint('❌ Error sending WebSocket message: $e');
      _scheduleReconnect();
      rethrow;
    }
  }

  Future<void> disconnect() async {
    _cancelReconnect();
    
    if (_channel != null) {
      try {
        await _channel!.sink.close();
      } catch (e) {
        debugPrint('Error closing WebSocket: $e');
      } finally {
        _channel = null;
        _isConnected = false;
      }
    }
  }

  // Add this method to expose the connection status stream
  Stream<bool> get connectionStatus async* {
    yield _isConnected;
    await for (final message in _streamController.stream) {
      if (message.contains('"type":"connection_closed"')) {
        yield false;
      } else if (message.contains('"type":"connection_established"')) {
        yield true;
      }
    }
  }
}
