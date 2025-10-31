import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;

class WebSocketService {
  WebSocketChannel? _channel;
  StreamController<bool> _connectionStatusController = StreamController<bool>.broadcast();
  bool _isConnected = false;
  Timer? _reconnectTimer;
  bool _shouldReconnect = true;
  String? _currentUrl;
  int _reconnectAttempts = 0;
  static const int maxReconnectAttempts = 5;
  static const Duration initialReconnectDelay = Duration(seconds: 2);
  static const Duration maxReconnectDelay = Duration(seconds: 30);

  // Stream to broadcast connection status.
  Stream<bool> get connectionStatus => _connectionStatusController.stream;
  bool get isConnected => _isConnected;

  void connect(String url) {
    if (_isConnected && _currentUrl == url) {
      debugPrint('[WebSocketService] ✅ Already connected to WebSocket');
      return;
    }
    
    _currentUrl = url;
    _shouldReconnect = true;
    _reconnectAttempts = 0;
    
    _connectInternal();
  }
  
  void _connectInternal() async {
    if (_isConnected) return;
    
    // Cancel any pending reconnection
    _cancelReconnect();
    
    debugPrint('[WebSocketService] 🔄 Attempting to connect to: $_currentUrl');
    
    try {
      // Close any existing connection
      await _disconnectInternal();
      
      // Parse the URI and log details
      final uri = Uri.parse(_currentUrl!);
      debugPrint('[WebSocketService] 📡 Connecting to WebSocket at ${uri.host}:${uri.port}');
      debugPrint('[WebSocketService] 🔗 Full URL: $_currentUrl');
      
      // Create new WebSocket connection
      _channel = WebSocketChannel.connect(uri);
      _isConnected = true;
      _reconnectAttempts = 0; // Reset reconnect attempts on successful connection
      _connectionStatusController.add(true);
      
      debugPrint('[WebSocketService] ✅ Successfully connected to WebSocket');

      // Set up message handler
      _channel!.stream.listen(
        _onMessage,
        onDone: _onDisconnect,
        onError: _onError,
        cancelOnError: true,
      );
      
    } catch (e, stackTrace) {
      _onError(e, stackTrace);
    }
  }
  
  void _onMessage(dynamic message) {
    debugPrint('[WebSocketService] 📨 Received message: $message');
    // Messages are handled by the provider's listener
  }
  
  void _onDisconnect() {
    _isConnected = false;
    _connectionStatusController.add(false);
    debugPrint('[WebSocketService] 🔌 WebSocket connection closed');
    
    if (_shouldReconnect) {
      _scheduleReconnect();
    }
  }
  
  void _onError(error, [StackTrace? stackTrace]) {
    _isConnected = false;
    _connectionStatusController.add(false);
    debugPrint('[WebSocketService] ❌ WebSocket error: $error');
    
    if (error is Error) {
      debugPrint('[WebSocketService] 🚨 Error stack trace: ${error.stackTrace}');
    } else if (stackTrace != null) {
      debugPrint('[WebSocketService] 🚨 Stack trace: $stackTrace');
    }
    
    if (_shouldReconnect) {
      _scheduleReconnect();
    }
  }
  
  void _scheduleReconnect() {
    if (!_shouldReconnect || _reconnectTimer != null) return;
    
    _reconnectAttempts++;
    
    if (_reconnectAttempts > maxReconnectAttempts) {
      debugPrint('[WebSocketService] ❌ Max reconnection attempts reached');
      return;
    }
    
    // Exponential backoff with jitter
    final delay = Duration(
      milliseconds: (initialReconnectDelay.inMilliseconds * 
                   (1 << (_reconnectAttempts - 1))).clamp(
                     initialReconnectDelay.inMilliseconds,
                     maxReconnectDelay.inMilliseconds,
                   ) as int,
    );
    
    debugPrint('[WebSocketService] ⏳ Will attempt to reconnect in ${delay.inSeconds} seconds...');
    
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      if (_shouldReconnect) {
        _connectInternal();
      }
    });
  }
  
  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }
  
  Future<void> _disconnectInternal() async {
    try {
      if (_channel != null) {
        await _channel!.sink.close(status.goingAway);
      }
    } catch (e) {
      debugPrint('[WebSocketService] Error closing WebSocket: $e');
    } finally {
      _channel = null;
      _isConnected = false;
    }
  }

  Stream<dynamic>? get stream => _channel?.stream;

  void sendMessage(String message) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(message);
      debugPrint('[WebSocketService] Sent: $message');
    } else {
      debugPrint('[WebSocketService] Cannot send message: not connected.');
    }
  }

  Future<void> disconnect() async {
    _shouldReconnect = false;
    _cancelReconnect();
    await _disconnectInternal();
    _connectionStatusController.add(false);
    debugPrint('[WebSocketService] Disconnected.');
  }
}
