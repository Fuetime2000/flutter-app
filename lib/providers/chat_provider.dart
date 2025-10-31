import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fuetime_app/models/chat_models.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/services/chat_service.dart';
import 'package:fuetime_app/services/web_socket_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatProvider with ChangeNotifier {
  final ChatService _chatService = ChatService();
  final WebSocketService _webSocketService = WebSocketService();
  bool _isWebSocketConnected = false;

  List<Conversation> _conversations = [];
  bool _isLoading = false;
  String? _error;
  int? _currentUserId;
  bool _hasMore = true;
  final int _limit = 20;
  DateTime? _lastLoadTime;
  static const Duration _cacheValidDuration = Duration(minutes: 2);

  List<Conversation> get conversations => _conversations;
  bool get isLoading => _isLoading;
  String? get errorMessage => _error;
  bool get hasMore => _hasMore;
  DateTime? get lastLoadTime => _lastLoadTime;

  // State for the active chat detail screen
  List<Message> _activeConversationMessages = [];
  bool _isLoadingMessages = false;
  int? _activeChatPartnerId;
  
  // Typing indicators
  final Map<int, bool> _typingStatus = {}; // user_id -> isTyping
  Timer? _typingTimer;
  static const Duration _typingTimeout = Duration(seconds: 3);
  
  // Online status
  final Map<int, bool> _onlineStatus = {}; // user_id -> isOnline
  Timer? _presenceTimer;

  List<Message> get activeConversationMessages => _activeConversationMessages;
  bool get isLoadingMessages => _isLoadingMessages;
  int? get activeChatPartnerId => _activeChatPartnerId;
  int? get currentUserId => _currentUserId;
  int get totalUnreadCount => _conversations.fold(0, (sum, conversation) => sum + conversation.unreadCount);

  ChatProvider() {
    _loadCurrentUser();
    _setupWebSocketListeners();
    _startPresenceUpdates();
  }
  
  void _setupWebSocketListeners() {
    // Handle WebSocket connection status
    _webSocketService.connectionStatus.listen((isConnected) {
      if (isConnected) {
        debugPrint('[ChatProvider] ✅ WebSocket connected');
        // Resubscribe to channels or resend pending messages
        _resubscribeToActiveChat();
      } else {
        debugPrint('[ChatProvider] ❌ WebSocket disconnected');
      }
    });
  }
  
  void _startPresenceUpdates() {
    // Update presence status periodically
    _presenceTimer?.cancel();
    _presenceTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_currentUserId != null) {
        _sendPresenceUpdate();
      }
    });
  }
  
  void _sendPresenceUpdate() {
    if (_currentUserId == null || !_isWebSocketConnected) return;
    
    final presenceData = {
      'type': 'presence',
      'user_id': _currentUserId,
      'status': 'online',
      'timestamp': DateTime.now().toIso8601String(),
    };
    
    _webSocketService.sendMessage(jsonEncode(presenceData));
  }
  
  void _resubscribeToActiveChat() {
    if (_activeChatPartnerId != null) {
      // Resubscribe to the active chat
      final subscriptionData = {
        'type': 'subscribe',
        'user_id': _currentUserId,
        'target_user_id': _activeChatPartnerId,
      };
      _webSocketService.sendMessage(jsonEncode(subscriptionData));
    }
  }

  Future<void> _debugLogAllPreferences(SharedPreferences prefs) async {
    debugPrint('[ChatProvider] === DEBUG: All SharedPreferences ===');
    final allKeys = prefs.getKeys();
    for (final key in allKeys) {
      final value = prefs.get(key);
      debugPrint('[ChatProvider] $key: $value (${value?.runtimeType})');
    }
    debugPrint('[ChatProvider] ================================');
  }

  Future<void> _loadCurrentUser() async {
    try {
      debugPrint('[ChatProvider] Loading current user from SharedPreferences...');
      final prefs = await SharedPreferences.getInstance();
      
      // Debug: Log all SharedPreferences values
      await _debugLogAllPreferences(prefs);
      
      // Try to get the raw value first
      final dynamic rawValue = prefs.get('user_id');
      debugPrint('[ChatProvider] Raw user_id value: $rawValue (type: ${rawValue?.runtimeType})');
      
      // Handle different types
      if (rawValue is int) {
        _currentUserId = rawValue;
      } else if (rawValue is String) {
        _currentUserId = int.tryParse(rawValue);
        if (_currentUserId != null) {
          // Update to store as int for future
          await prefs.setInt('user_id', _currentUserId!);
          debugPrint('[ChatProvider] Updated user_id to int type in SharedPreferences');
        }
      } else if (rawValue != null) {
        // If it's some other type, try to convert to string and parse
        final stringValue = rawValue.toString();
        _currentUserId = int.tryParse(stringValue);
        if (_currentUserId != null) {
          await prefs.setInt('user_id', _currentUserId!);
          debugPrint('[ChatProvider] Converted and updated user_id to int type');
        }
      }
      
      debugPrint('[ChatProvider] Final user ID: $_currentUserId (type: ${_currentUserId.runtimeType})');
      
      debugPrint('[ChatProvider] Loaded user ID: $_currentUserId');
      debugPrint('[ChatProvider] Auth token present: ${ApiService.token != null && ApiService.token!.isNotEmpty}');
      
      if (_currentUserId != null) {
        debugPrint('[ChatProvider] User ID is valid, initializing WebSocket connection');
        // Token is loaded and available statically in ApiService
        connectToWebSocket();
      } else {
        debugPrint('[ChatProvider] ❌ No valid user ID found in SharedPreferences');
      }
    } catch (e) {
      debugPrint('[ChatProvider] ❌ Error loading current user: $e');
      _error = 'Failed to load user session';
      notifyListeners();
    }
  }

  Future<void> connectToWebSocket() async {
    try {
      if (_currentUserId == null) {
        debugPrint('[ChatProvider] ❌ Cannot connect to WebSocket: Current user ID is null');
        return;
      }
      
      if (ApiService.token == null || ApiService.token!.isEmpty) {
        debugPrint('[ChatProvider] ❌ Cannot connect to WebSocket: Token is null or empty');
        return;
      }

      final userId = _currentUserId.toString();
      
      debugPrint('[ChatProvider] 🔌 Attempting to connect to WebSocket for user $userId');

      // Connect to WebSocket with just the path
      // The WebSocketService will handle combining this with the base WebSocket URL from AppConfig
      await _webSocketService.connect('/user/$userId/');
      
      // Listen to connection status
      _webSocketService.connectionStatus.listen((isConnected) {
        _isWebSocketConnected = isConnected;
        if (isConnected) {
          debugPrint('[ChatProvider] ✅ WebSocket connection established');
        } else {
          debugPrint('[ChatProvider] 🔌 WebSocket disconnected');
        }
        notifyListeners();
      });

      // Listen to incoming messages
      _webSocketService.messageStream.listen(
        _handleWebSocketMessage,
        onError: (error) {
          debugPrint('[ChatProvider] ❌ WebSocket message error: $error');
          _isWebSocketConnected = false;
          notifyListeners();
        },
        onDone: () {
          debugPrint('[ChatProvider] 🔌 WebSocket message stream closed');
          _isWebSocketConnected = false;
          notifyListeners();
        },
      );
      
    } catch (e) {
      _isWebSocketConnected = false;
      notifyListeners();
      debugPrint('[ChatProvider] ❌ Error in connectToWebSocket: $e');
      rethrow;
    }
  }

  void _handleWebSocketMessage(dynamic message) {
    debugPrint('[ChatProvider] 📥 Received WebSocket message: $message');
    try {
      // Handle both direct JSON objects and stringified JSON
      Map<String, dynamic> data;
      if (message is String) {
        data = jsonDecode(message);
      } else if (message is Map) {
        data = Map<String, dynamic>.from(message);
      } else {
        debugPrint('[ChatProvider] ⚠️ Invalid message format (not a string or map)');
        return;
      }
      
      debugPrint('[ChatProvider] Decoded data: $data');

      // Handle different message formats - check for 'data' field or use the message directly
      final messageData = data['data'] ?? data;
      
      if (messageData == null) {
        debugPrint('[ChatProvider] ⚠️ Message data is null');
        return;
      }
      
      // Convert to Map if it's a string (nested JSON)
      final Map<String, dynamic> messageMap = messageData is String 
          ? jsonDecode(messageData) 
          : Map<String, dynamic>.from(messageData);
          
      if (messageMap.isEmpty) {
        debugPrint('[ChatProvider] ⚠️ Empty message data');
        return;
      }
      
      // Handle different message types
      final messageType = messageData['type']?.toString() ?? 'chat_message';
      
      switch (messageType) {
        case 'typing':
          _handleTypingIndicator(messageData);
          return;
          
        case 'presence':
          _handlePresenceUpdate(messageData);
          return;
          
        case 'chat_message':
          // Continue with normal message processing
          break;
          
        default:
          debugPrint('[ChatProvider] Unknown message type: $messageType');
          return;
      }

      // Create a deep copy of the message data to modify
      final Map<String, dynamic> processedData = Map<String, dynamic>.from(messageMap);

      // Debug log the raw message data
      debugPrint('[ChatProvider] Raw message data: $processedData');

      // Check if this is a sent message confirmation
      final bool isSentMessage = processedData['is_sent'] == true || 
                               processedData['is_sent'] == 1 ||
                               processedData['is_sent'] == '1' ||
                               (processedData['sender_id'] != null && 
                                _currentUserId != null && 
                                processedData['sender_id'].toString() == _currentUserId.toString());

      // Log the current state for debugging
      debugPrint('[ChatProvider] Current User ID: $_currentUserId');
      debugPrint('[ChatProvider] Active Chat Partner ID: $_activeChatPartnerId');
      debugPrint('[ChatProvider] Is sent message: $isSentMessage');

      // Extract or infer sender and receiver IDs
      int? senderId;
      int? receiverId;

      // Try to get IDs from the message data
      senderId = _extractUserId(processedData, 'sender_id', 'sender');
      receiverId = _extractUserId(processedData, 'receiver_id', 'receiver');

      // If we're still missing IDs, try to infer them from the context
      if (senderId == null || senderId == 0) {
        if (isSentMessage && _currentUserId != null) {
          // For sent messages, the sender is the current user
          senderId = _currentUserId;
          processedData['sender_id'] = senderId;
          debugPrint('[ChatProvider] Inferred sender_id: $senderId (current user)');
        } else if (_activeChatPartnerId != null) {
          // For received messages, if we don't have a sender, use the active chat partner
          senderId = _activeChatPartnerId;
          processedData['sender_id'] = senderId;
          debugPrint('[ChatProvider] Inferred sender_id: $senderId (active chat)');
        }
      }

      if (receiverId == null || receiverId == 0) {
        if (isSentMessage && _activeChatPartnerId != null) {
          // For sent messages, the receiver is the active chat partner
          receiverId = _activeChatPartnerId;
          processedData['receiver_id'] = receiverId;
          debugPrint('[ChatProvider] Inferred receiver_id: $receiverId (active chat)');
        } else if (_currentUserId != null) {
          // For received messages, the receiver is the current user
          receiverId = _currentUserId;
          processedData['receiver_id'] = receiverId;
          debugPrint('[ChatProvider] Inferred receiver_id: $receiverId (current user)');
        }
      }

      // Final validation
      if (senderId == null || senderId == 0 || receiverId == null || receiverId == 0) {
        debugPrint('[ChatProvider] ❌ Invalid sender/receiver IDs - senderId: $senderId, receiverId: $receiverId');
        debugPrint('[ChatProvider] Raw message data: $processedData');
        debugPrint('[ChatProvider] First message - senderId: $senderId, currentUserId: $_currentUserId, otherUserId: $_activeChatPartnerId, isMe: ${senderId == _currentUserId}, effectiveIsMe: ${senderId == _currentUserId}');
        return; // Skip processing if we still don't have valid IDs
      }

      // Log the final IDs after processing
      debugPrint('[ChatProvider] Message details: sender_id=$senderId, receiver_id=$receiverId');
      debugPrint('[ChatProvider] Current state: _activeChatPartnerId=$_activeChatPartnerId, _currentUserId=$_currentUserId');

      // Check if the message is for the active chat
      final isForCurrentUser = receiverId == _currentUserId;
      final isFromActiveChat = _activeChatPartnerId != null && 
          (senderId == _activeChatPartnerId || receiverId == _activeChatPartnerId);
      
      debugPrint('[ChatProvider] Is this message for the current user? $isForCurrentUser');
      debugPrint('[ChatProvider] Is this message for the active chat? $isFromActiveChat');

      // Process the message if it's for the current user or the active chat
      if (isForCurrentUser || isFromActiveChat) {
        debugPrint('[ChatProvider] ✅ Processing message...');
        
        // Create message from the processed data
        final newMessage = Message.fromJson(processedData);
        debugPrint('[ChatProvider] Parsed new message: ${newMessage.toJson()}');

        // Avoid duplicates
        if (_activeConversationMessages.any((m) => m.id == newMessage.id)) {
          debugPrint('[ChatProvider] ⚠️ Duplicate message ID ${newMessage.id} received, ignoring.');
          return;
        }

        // Handle message from current user (confirmation of sent message)
        if (newMessage.senderId == _currentUserId) {
          final tempMessageId = messageData['client_message_id'];
          debugPrint('[ChatProvider] Message is from current user. Checking for optimistic message with client_id: $tempMessageId');
          
          if (tempMessageId != null) {
            // Optimistic messages have negative temp IDs
            final index = _activeConversationMessages.indexWhere(
              (m) => m.id.toString() == tempMessageId.toString()
            );
            
            if (index != -1) {
              debugPrint('[ChatProvider] ✅ Found optimistic message at index $index. Replacing with confirmed message.');
              _activeConversationMessages[index] = newMessage;
              notifyListeners();
              return; // Exit after replacing
            } else {
              debugPrint('[ChatProvider] ⚠️ Optimistic message with client_id $tempMessageId not found.');
            }
          }
        }

        debugPrint('[ChatProvider] Adding new message to active conversation.');
        _activeConversationMessages.insert(0, newMessage);
        
        // Mark as read if it's the active chat
        if (isFromActiveChat) {
          markMessagesAsRead(_activeChatPartnerId!);
        } else {
          // Otherwise refresh the conversation list to update unread counts
          loadConversations(refresh: true);
        }
      }

      notifyListeners();
    } catch (e, stackTrace) {
      debugPrint('[ChatProvider] ❌ Error handling WebSocket message: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }

  Future<void> loadConversations({bool refresh = false}) async {
    if (_isLoading) return;

    // Check if we have cached data that's still valid
    if (!refresh && _conversations.isNotEmpty && _lastLoadTime != null) {
      final timeSinceLastLoad = DateTime.now().difference(_lastLoadTime!);
      if (timeSinceLastLoad < _cacheValidDuration) {
        debugPrint('[ChatProvider] Using cached conversations (${timeSinceLastLoad.inSeconds}s old)');
        return; // Use cached data
      }
    }

    _isLoading = true;
    if (refresh) {
      _conversations = [];
      _hasMore = true;
    }
    notifyListeners();

    try {
      final newConversations = await _chatService.getConversations(
        offset: refresh ? 0 : _conversations.length,
        limit: _limit,
      );
      
      if (refresh) {
        _conversations = newConversations;
      } else {
        _conversations.addAll(newConversations);
      }
      
      _hasMore = newConversations.length == _limit;
      _error = null;
      _lastLoadTime = DateTime.now();
      debugPrint('[ChatProvider] Loaded ${newConversations.length} conversations');
    } catch (e) {
      _error = e.toString();
      debugPrint('[ChatProvider] Error loading conversations: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markMessagesAsRead(int userId) async {
    final index = _conversations.indexWhere((c) => c.userId == userId);
    if (index != -1 && _conversations[index].unreadCount > 0) {
      final originalUnreadCount = _conversations[index].unreadCount;
      
      // Optimistically update UI
      _conversations[index] = _conversations[index].copyWith(unreadCount: 0);
      notifyListeners();
      
      try {
        debugPrint('[ChatProvider] Marking messages as read for user: $userId');
        final success = await _chatService.markMessagesAsRead(senderId: userId);
        if (!success) {
          debugPrint('[ChatProvider] ❌ Server returned false for markMessagesAsRead');
          // Revert the unread count if server operation failed
          _conversations[index] = _conversations[index].copyWith(unreadCount: originalUnreadCount);
          notifyListeners();
        } else {
          debugPrint('[ChatProvider] ✅ Successfully marked messages as read');
        }
      } catch (e) {
        debugPrint('[ChatProvider] ❌ Failed to mark messages as read: $e');
        // Revert the unread count on error
        if (index < _conversations.length) {
          _conversations[index] = _conversations[index].copyWith(unreadCount: originalUnreadCount);
          notifyListeners();
        }
      }
    }
  }

  /// Extracts a user ID from message data, trying multiple possible field names and formats
  int? _extractUserId(Map<String, dynamic> data, String fieldName, String objectName) {
    debugPrint('[ChatProvider] Extracting $fieldName from data: $data');
    
    // Try direct field first (e.g., 'sender_id')
    if (data[fieldName] != null) {
      final value = data[fieldName];
      debugPrint('[ChatProvider] Found $fieldName directly: $value');
      
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return parsed;
      }
      return int.tryParse(value.toString());
    }
    
    // Try nested object (e.g., 'sender': {'id': 1})
    if (data[objectName] is Map) {
      final obj = data[objectName] as Map;
      debugPrint('[ChatProvider] Found $objectName object: $obj');
      
      // Try different ID field names
      for (final idField in ['id', 'user_id', 'userId', 'Id', 'ID']) {
        if (obj[idField] != null) {
          final value = obj[idField];
          debugPrint('[ChatProvider] Found ID in $objectName.$idField: $value');
          
          if (value is int) return value;
          if (value is num) return value.toInt();
          if (value is String) {
            final parsed = int.tryParse(value);
            if (parsed != null) return parsed;
          }
          return int.tryParse(value.toString());
        }
      }
    }
    
    // Try alternative field names (e.g., 'sender' instead of 'sender_id')
    final alternativeField = fieldName.replaceAll('_id', '');
    if (data[alternativeField] != null) {
      final value = data[alternativeField];
      debugPrint('[ChatProvider] Found alternative field $alternativeField: $value');
      
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return parsed;
      }
      return int.tryParse(value.toString());
    }
    
    // Try to find any field that might contain an ID
    for (final entry in data.entries) {
      if (entry.key.toLowerCase().contains('sender') || 
          entry.key.toLowerCase().contains('receiver') ||
          entry.key.toLowerCase().contains('user')) {
        final value = entry.value;
        if (value is int) return value;
        if (value is num) return value.toInt();
        if (value is String) {
          final parsed = int.tryParse(value);
          if (parsed != null) return parsed;
        }
      }
    }
    
    debugPrint('[ChatProvider] ❌ Could not extract $fieldName from data');
    return null;
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _presenceTimer?.cancel();
    _webSocketService.disconnect();
    super.dispose();
  }

  void clear() {
    _conversations = [];
    _isLoading = false;
    _error = null;
    _webSocketService.disconnect();
    notifyListeners();
  }

  Future<void> setActiveChat(int otherUserId) async {
    if (_activeChatPartnerId == otherUserId) {
      // If the chat is already active, refresh messages
      _isLoadingMessages = true;
      _activeConversationMessages = [];
      notifyListeners();
    } else {
      _activeChatPartnerId = otherUserId;
      _isLoadingMessages = true;
      _activeConversationMessages = [];
      notifyListeners();
    }

    try {
      // Load messages
      final messages = await _chatService.getMessages(otherUserId: otherUserId);
      _activeConversationMessages = messages.reversed.toList();
      
      // Mark messages as read
      await markMessagesAsRead(otherUserId);
      await markMessagesAsRead(otherUserId);
    } catch (e) {
      _error = 'Failed to load messages: $e';
      notifyListeners();
      rethrow;
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  Future<void> sendMessage(int receiverId, String content) async {
    if (_currentUserId == null) {
      debugPrint('[ChatProvider] Cannot send message: Current user ID is null');
      return;
    }

    // Create a temporary message for optimistic UI update
    final tempMessageId = -DateTime.now().millisecondsSinceEpoch; // Negative ID for temporary message
    final tempMessage = Message(
      id: tempMessageId,
      senderId: _currentUserId!,
      receiverId: receiverId,
      content: content,
      isRead: false,
      isSent: true,
      createdAt: DateTime.now(),
    );

    // Add the temporary message to the active conversation
    if (_activeChatPartnerId == receiverId) {
      _activeConversationMessages.insert(0, tempMessage);
      notifyListeners();
    }

    try {
      final messageData = {
        'type': 'chat_message',
        'sender_id': _currentUserId,
        'receiver_id': receiverId,
        'content': content,
        'client_message_id': tempMessageId.toString(),
        'created_at': DateTime.now().toIso8601String(),
      };

      // Try WebSocket first if connected
      if (_isWebSocketConnected) {
        await _webSocketService.sendMessage(jsonEncode(messageData));
      } else {
        // Fallback to HTTP if WebSocket is not available
        debugPrint('[ChatProvider] WebSocket not connected, falling back to HTTP');
        await _chatService.sendMessage(
          receiverId: receiverId,
          content: content,
        );
      }

      // The actual message with server-generated ID will be received via WebSocket or poll
      // and will replace this temporary message
    } catch (e) {
      debugPrint('[ChatProvider] ❌ Error sending message: $e');
      
      // Update message status to indicate failure
      if (_activeChatPartnerId == receiverId) {
        final index = _activeConversationMessages.indexWhere((m) => m.id == tempMessageId);
        if (index != -1) {
          _activeConversationMessages.removeAt(index);
          notifyListeners();
        }
      }
      
      rethrow;
    }
  }
  
  // Typing indicator methods
  void sendTypingStatus({required int receiverId, bool isTyping = true}) {
    if (_currentUserId == null || !_isWebSocketConnected) return;
    
    final typingData = {
      'type': 'typing',
      'sender_id': _currentUserId,
      'receiver_id': receiverId,
      'is_typing': isTyping,
      'timestamp': DateTime.now().toIso8601String(),
    };
    
    _webSocketService.sendMessage(jsonEncode(typingData));
    
    // Auto-clear typing status after timeout
    if (isTyping) {
      _typingTimer?.cancel();
      _typingTimer = Timer(_typingTimeout, () {
        sendTypingStatus(receiverId: receiverId, isTyping: false);
      });
    }
  }
  
  void _handleTypingIndicator(Map<String, dynamic> data) {
    try {
      final senderId = _extractUserId(data, 'sender_id', 'sender');
      final isTyping = data['is_typing'] == true || data['is_typing'] == 'true';
      
      if (senderId != null) {
        _typingStatus[senderId] = isTyping;
        notifyListeners();
        
        // Auto-clear typing status after timeout
        if (isTyping) {
          Future.delayed(_typingTimeout, () {
            if (_typingStatus[senderId] == true) {
              _typingStatus.remove(senderId);
              notifyListeners();
            }
          });
        }
      }
    } catch (e) {
      debugPrint('[ChatProvider] Error handling typing indicator: $e');
    }
  }
  
  bool isUserTyping(int userId) => _typingStatus[userId] == true;
  
  void _handlePresenceUpdate(Map<String, dynamic> data) {
    try {
      final userId = _extractUserId(data, 'user_id', 'user');
      final isOnline = data['status'] == 'online';
      
      if (userId != null) {
        _onlineStatus[userId] = isOnline;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[ChatProvider] Error handling presence update: $e');
    }
  }
  
  bool isUserOnline(int userId) => _onlineStatus[userId] == true;

  void clearActiveChat() {
    _activeChatPartnerId = null;
    _activeConversationMessages = [];
    notifyListeners();
  }

  /// Deletes a specific message
  Future<void> deleteMessage(int messageId) async {
    try {
      // First remove the message from the active conversation
      _activeConversationMessages.removeWhere((message) => message.id == messageId);
      notifyListeners();

      // Call the API to delete the message from the server
      // The service will handle cases where the message is already deleted
      await _chatService.deleteMessage(messageId);

      // Refresh the conversation list to update the last message preview
      // This is done in the background and we don't need to await it
      // If it fails, it will be retried on the next load
      unawaited(loadConversations(refresh: true).catchError((e) {
        debugPrint('Error refreshing conversations after message deletion: $e');
      }));
    } catch (e) {
      debugPrint('Error in deleteMessage: $e');
      // Don't rethrow the error since we've already handled the UI update
      // This prevents showing an error to the user for something that's already been handled
    }
  }

  /// Clears all messages in the current chat
  Future<void> clearChatHistory(int otherUserId) async {
    try {
      // Clear messages from the active conversation
      if (_activeChatPartnerId == otherUserId) {
        _activeConversationMessages.clear();
        notifyListeners();
      }

      // Call the API to clear chat history
      await _chatService.clearChatHistory(otherUserId);

      // Refresh the conversation list
      await loadConversations(refresh: true);
    } catch (e) {
      debugPrint('Error clearing chat history: $e');
      rethrow;
    }
  }
}
