import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';

class Message {
  final int id;
  final int senderId;
  final int receiverId;
  final String content;
  final bool isRead;
  final DateTime createdAt;
  final String? attachment;
  final bool isSent;

  Message({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.isRead,
    required this.createdAt,
    this.attachment,
    required this.isSent,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    try {
      // Handle different message formats
      final Map<String, dynamic> messageData;
      
      // Check if the message is wrapped in a 'data' field (API response format)
      if (json.containsKey('data') && json['data'] is Map<String, dynamic>) {
        messageData = Map<String, dynamic>.from(json['data'] as Map);
      } else {
        messageData = json;
      }
      
      // Parse required fields with type checking and fallbacks
      final id = messageData['id'] is int 
          ? messageData['id'] as int 
          : int.tryParse(messageData['id']?.toString() ?? '0') ?? 0;
          
      // Handle sender_id - could be direct or nested in a 'sender' object
      final senderId = _extractUserId(messageData, 'sender_id', 'sender');
      
      // Handle receiver_id - could be direct or nested in a 'receiver' object
      final receiverId = _extractUserId(messageData, 'receiver_id', 'receiver');
      
      final content = (messageData['content']?.toString() ?? '').replaceAll('\\n', '\n');
      final isRead = messageData['is_read'] == true || 
                    messageData['is_read'] == 1 ||
                    messageData['is_read'] == '1';

      // Handle date parsing safely
      DateTime createdAt;
      try {
        final dateString = messageData['created_at']?.toString();
        createdAt = dateString != null ? DateTime.parse(dateString) : DateTime.now();
      } catch (e) {
        debugPrint('⚠️ Failed to parse created_at: ${messageData['created_at']}');
        createdAt = DateTime.now();
      }

      // Handle optional fields
      final attachment = messageData['attachment'] as String?;
      final isSent = messageData['is_sent'] == true || 
                    messageData['is_sent'] == 1 ||
                    messageData['is_sent'] == '1';

      // Validate that we have reasonable IDs
      if (id <= 0) {
        debugPrint('⚠️ Invalid message ID: $id, using timestamp as fallback');
      }

      if (senderId <= 0 || receiverId <= 0) {
        debugPrint('⚠️ Invalid sender/receiver IDs - senderId: $senderId, receiverId: $receiverId');
        debugPrint('Raw message data: ${jsonEncode(messageData)}');
      }

      return Message(
        id: id,
        senderId: senderId,
        receiverId: receiverId,
        content: content,
        isRead: isRead,
        createdAt: createdAt,
        attachment: attachment,
        isSent: isSent,
      );
    } catch (e, stackTrace) {
      debugPrint('❌ Error parsing Message: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('Problematic JSON: $json');

      // Return a safe fallback message
      return Message(
        id: DateTime.now().millisecondsSinceEpoch, // Use timestamp as ID
        senderId: 0,
        receiverId: 0,
        content: json['content'] as String? ?? 'Failed to load message',
        isRead: false,
        createdAt: DateTime.now(),
        isSent: false,
      );
    }
  }

  /// Helper method to extract user ID from different possible field names and structures
  static int _extractUserId(Map<String, dynamic> data, String fieldName, String objectName) {
    // Try direct field first (e.g., 'sender_id')
    if (data[fieldName] != null) {
      if (data[fieldName] is int) return data[fieldName] as int;
      if (data[fieldName] is num) return (data[fieldName] as num).toInt();
      return int.tryParse(data[fieldName].toString()) ?? 0;
    }
    
    // Try nested object (e.g., 'sender': {'id': 1})
    if (data[objectName] is Map) {
      final obj = data[objectName] as Map;
      if (obj['id'] != null) {
        if (obj['id'] is int) return obj['id'] as int;
        if (obj['id'] is num) return (obj['id'] as num).toInt();
        return int.tryParse(obj['id'].toString()) ?? 0;
      }
    }
    
    // Fallback to 0 if ID not found
    return 0;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'content': content,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
      'attachment': attachment,
      'is_sent': isSent,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  String get formattedTime {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inDays > 7) {
      return DateFormat('MMM d, y').format(createdAt);
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  Message copyWith({
    int? id,
    int? senderId,
    int? receiverId,
    String? content,
    bool? isRead,
    DateTime? createdAt,
    String? attachment,
    bool? isSent,
  }) {
    return Message(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      content: content ?? this.content,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      attachment: attachment ?? this.attachment,
      isSent: isSent ?? this.isSent,
    );
  }
}

class Conversation {
  final int userId;
  final String fullName;
  final String? photo;
  final String userType;
  final String? profession;
  final Message lastMessage;
  final int unreadCount;
  final bool? isOnline;

  Conversation({
    required this.userId,
    required this.fullName,
    this.photo,
    required this.userType,
    this.profession,
    required this.lastMessage,
    required this.unreadCount,
    this.isOnline = false,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    try {
      // Debug log the incoming JSON
      debugPrint('Conversation JSON: $json');
      
      // Parse required fields with type checking
      final userId = (json['user_id'] as num?)?.toInt() ?? 0;
      final fullName = json['full_name'] as String? ?? 'Unknown';
      
      // Handle photo URL - could be in different formats
      String? photo;
      if (json['photo'] != null) {
        if (json['photo'] is String) {
          photo = json['photo'] as String;
          // Check if the URL is relative and needs the base URL
          if (photo.isNotEmpty && !photo.startsWith('http')) {
            photo = '${ApiService.baseUrl}${photo.startsWith('/') ? '' : '/'}$photo';
            debugPrint('Converted relative photo URL to: $photo');
          }
        } else if (json['photo'] is Map) {
          // Handle case where photo is an object with a URL property
          final photoObj = json['photo'] as Map;
          photo = photoObj['url'] as String? ?? 
                 photoObj['path'] as String?;
          
          if (photo != null && !photo.startsWith('http')) {
            photo = '${ApiService.baseUrl}${photo.startsWith('/') ? '' : '/'}$photo';
          }
        }
      }
      
      debugPrint('Processed photo URL: $photo');
      
      final userType = json['user_type'] as String? ?? 'user';
      final profession = json['profession'] as String?;
      final isOnline = json['is_online'] as bool? ?? false;
      
      // Parse last message
      Message lastMessage;
      if (json['last_message'] is Map) {
        lastMessage = Message.fromJson(Map<String, dynamic>.from(json['last_message']));
      } else {
        lastMessage = Message(
          id: 0,
          senderId: 0,
          receiverId: 0,
          content: 'No messages yet',
          isRead: true,
          createdAt: DateTime.now(),
          isSent: false,
        );
      }
      
      // Parse unread count
      final unreadCount = (json['unread_count'] as num?)?.toInt() ?? 0;

      return Conversation(
        userId: userId,
        fullName: fullName,
        photo: photo,
        userType: userType,
        profession: profession,
        lastMessage: lastMessage,
        unreadCount: unreadCount,
        isOnline: isOnline,
      );
    } catch (e, stackTrace) {
      debugPrint('❌ Error parsing Conversation: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('Problematic JSON: $json');
      rethrow;
    }
  }

  Conversation copyWith({
    int? userId,
    String? fullName,
    String? photo,
    String? userType,
    String? profession,
    Message? lastMessage,
    int? unreadCount,
    bool? isOnline,
  }) {
    return Conversation(
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      photo: photo ?? this.photo,
      userType: userType ?? this.userType,
      profession: profession ?? this.profession,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      isOnline: isOnline ?? this.isOnline,
    );
  }
}
