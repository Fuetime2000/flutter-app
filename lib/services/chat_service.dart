import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_models.dart';
import 'api_service.dart';

class ChatService {
  static const int _timeout = 30; // seconds
  
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  // Get auth token from shared preferences
  Future<String?> _getAuthToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // First try to get the token using 'token' key (used by API service)
      final token = prefs.getString('token') ?? 
                  // Fallback to 'access_token' if 'token' is not found
                  prefs.getString('access_token');
      
      if (token == null || token.isEmpty) {
        debugPrint('❌ No auth token found in SharedPreferences');
        return null;
      }
      
      return token;
    } catch (e) {
      debugPrint('❌ Error getting auth token: $e');
      return null;
    }
  }

  // Get headers with auth token
  Future<Map<String, String>> _getHeaders() async {
    try {
      final token = await _getAuthToken();
      if (token == null || token.isEmpty) {
        debugPrint('❌ No auth token available for request');
        throw Exception('Authentication token not found');
      }
      
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        'X-Requested-With': 'XMLHttpRequest',
      };
      
      debugPrint('✅ Headers prepared with token');
      return headers;
    } catch (e) {
      debugPrint('❌ Error preparing headers: $e');
      rethrow;
    }
  }

  // Get list of conversations
  Future<List<Conversation>> getConversations({int limit = 20, int offset = 0}) async {
    debugPrint('=== Starting getConversations ===');
    debugPrint('Limit: $limit, Offset: $offset');
    
    http.Response? response;
    
    try {
      // 1. Get authentication token
      debugPrint('Getting auth token...');
      final token = await _getAuthToken();
      if (token == null || token.isEmpty) {
        debugPrint('❌ No auth token found in SharedPreferences');
        throw Exception('Authentication required. Please log in again.');
      }
      debugPrint('✅ Auth token found');
      
      // Get current user ID for debugging
      final prefs = await SharedPreferences.getInstance();
      
      // Try to get user ID as int first, then as String
      dynamic userId = prefs.get('user_id');
      
      // Handle different types
      if (userId == null) {
        throw Exception('User ID not found. Please log in again.');
      }
      
      // Convert to string for the API
      final userIdStr = userId.toString();
      debugPrint('Current user ID: $userId (type: ${userId.runtimeType})');
      
      if (userIdStr.isEmpty) {
        throw Exception('Invalid user ID. Please log in again.');
      }
      
      // 2. Prepare request with correct API endpoint
      final url = '${ApiService.baseUrl}/api/v1/chat/conversations?limit=$limit&offset=$offset';
      debugPrint('\n📡 Making request to: $url');
      
      final headers = await _getHeaders();
      debugPrint('Request headers: ${headers.keys.join(', ')}');
      
      // 3. Make the HTTP request
      debugPrint('\n⏳ Sending GET request...');
      final stopwatch = Stopwatch()..start();
      
      try {
        response = await http.get(
          Uri.parse(url),
          headers: headers,
        ).timeout(
          const Duration(seconds: _timeout),
          onTimeout: () {
            debugPrint('\n⏰ Request timed out after ${_timeout} seconds');
            throw TimeoutException('Request timed out after ${_timeout} seconds');
          },
        );
        
        // Check if response is HTML (which would indicate an error page)
        if (response.headers['content-type']?.contains('text/html') ?? false) {
          debugPrint('❌ Received HTML response instead of JSON. This usually means the server is down or the endpoint is incorrect.');
          debugPrint('Response status: ${response.statusCode}');
          debugPrint('Response headers: ${response.headers}');
          debugPrint('Response body start: ${response.body.length > 200 ? response.body.substring(0, 200) + '...' : response.body}');
          throw Exception('Server error: Received an HTML error page. The server might be down or the endpoint is incorrect.');
        }
        
      } on SocketException catch (e) {
        debugPrint('❌ Network error: $e');
        throw Exception('Unable to connect to the server. Please check your internet connection.');
      } on TimeoutException catch (e) {
        debugPrint('❌ Request timed out: $e');
        throw Exception('Connection timed out. Please check your internet connection and try again.');
      } on http.ClientException catch (e) {
        debugPrint('❌ HTTP Client error: $e');
        throw Exception('Network error occurred. Please check your connection.');
      } catch (e) {
        debugPrint('❌ Error making HTTP request: $e');
        rethrow;
      }
      
      stopwatch.stop();
      
      debugPrint('\n✅ Response received in ${stopwatch.elapsedMilliseconds}ms');
      debugPrint('Status code: ${response.statusCode}');
      debugPrint('Response headers: ${response.headers}');
      
      // 4. Parse response
      try {
        debugPrint('\n📦 Parsing response body...');
        final responseBody = utf8.decode(response.bodyBytes);
        debugPrint('Raw response body: $responseBody');
        
        final data = json.decode(responseBody);
        
        if (data is! Map) {
          throw FormatException('Expected JSON object but got ${data.runtimeType}');
        }
        
        debugPrint('Response data type: ${data.runtimeType}');
        debugPrint('Response keys: ${data.keys.join(', ')}');
        
        if (response.statusCode == 200) {
          if (data['status'] == 'success') {
            final List<dynamic> conversationsJson = data['data'] is List ? data['data'] : [];
            debugPrint('Found ${conversationsJson.length} conversations');
            
            if (conversationsJson.isNotEmpty) {
              final firstConvo = conversationsJson.first as Map;
              debugPrint('First conversation keys: ${firstConvo.keys.join(', ')}');
              debugPrint('First conversation data: $firstConvo');
              
              // Check photo field specifically
              if (firstConvo.containsKey('photo')) {
                debugPrint('Photo URL in response: ${firstConvo['photo']}');
                debugPrint('Photo URL type: ${firstConvo['photo']?.runtimeType}');
              }
            }
            
            try {
              final conversations = conversationsJson
                  .map<Conversation>((json) => Conversation.fromJson(json))
                  .toList();
                  
              debugPrint('✅ Successfully parsed ${conversations.length} conversations');
              return conversations;
            } catch (e) {
              debugPrint('❌ Error parsing conversations: $e');
              debugPrint('Problematic JSON: $conversationsJson');
              throw Exception('Error parsing conversations data');
            }
          } else {
            final errorMsg = data['message'] ?? 'Unknown error occurred';
            final errorDetails = data['error'] ?? 'No additional details';
            debugPrint('❌ API Error: $errorMsg');
            debugPrint('Error details: $errorDetails');
            throw Exception('$errorMsg: $errorDetails');
          }
        } else {
          final errorMsg = data['message'] ?? 'Request failed with status ${response.statusCode}';
          final errorDetails = data['error'] ?? 'No additional details';
          debugPrint('❌ Server Error (${response.statusCode}): $errorMsg');
          debugPrint('Error details: $errorDetails');
          throw Exception('$errorMsg (${response.statusCode})');
        }
      } catch (e, stackTrace) {
        debugPrint('❌ Error parsing response: $e');
        debugPrint('Stack trace: $stackTrace');
        debugPrint('Response body: ${response.body}');
        throw Exception('Failed to parse conversations data: $e');
      }
      
    } on FormatException catch (e) {
      debugPrint('❌ Format error: $e');
      if (response != null) {
        debugPrint('Response body: ${response.body}');
      } else {
        debugPrint('No response received');
      }
      throw Exception('Error processing server response. Please try again.');
    } catch (e, stackTrace) {
      debugPrint('❌ Unexpected error in getConversations: $e');
      debugPrint('Stack trace: $stackTrace');
      throw Exception('An unexpected error occurred. Please try again.');
    } finally {
      debugPrint('=== Finished getConversations ===\n');
    }
  }

  // Get messages with a specific user
  Future<List<Message>> getMessages({
    required int otherUserId,
    int limit = 50,
    int? beforeMessageId,
  }) async {
    try {
      final headers = await _getHeaders();
      String url = '${ApiService.baseUrl}/api/v1/chat/messages/$otherUserId?limit=$limit';
      if (beforeMessageId != null) {
        url += '&before=$beforeMessageId';
      }
      debugPrint('\n📡 Fetching messages from: $url');

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: _timeout));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final List<dynamic> messagesJson = data['data'];
          return messagesJson
              .map((json) => Message.fromJson(json))
              .toList();
        }
      }
      throw Exception('Failed to load messages');
    } catch (e) {
      debugPrint('Error getting messages: $e');
      rethrow;
    }
  }

  // Send a message
  Future<Message> sendMessage({
    required int receiverId,
    required String content,
    String? attachmentPath,
  }) async {
    debugPrint('\n=== Sending Message ===');
    debugPrint('To: $receiverId');
    debugPrint('Content: $content');
    if (attachmentPath != null) debugPrint('Attachment: $attachmentPath');
    
    try {
      final headers = await _getHeaders();
      headers['Content-Type'] = 'application/json';  // Ensure content type is set
      
      final body = {
        'receiver_id': receiverId,
        'content': content,
        if (attachmentPath != null) 'attachment': attachmentPath,
      };

      final url = '${ApiService.baseUrl}/api/v1/chat/messages';
      debugPrint('\n📡 Sending POST request to: $url');
      debugPrint('Request body: $body');

      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: json.encode(body),
      ).timeout(const Duration(seconds: _timeout));

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          debugPrint('✅ Message sent successfully');
          return Message.fromJson({
            ...data['data'],
            'is_sent': true,
          });
        } else {
          debugPrint('❌ Server returned error: ${data['message'] ?? 'Unknown error'}');
        }
      } else {
        debugPrint('❌ Server returned status code: ${response.statusCode}');
      }
      throw Exception('Failed to send message. Status: ${response.statusCode}');
    } catch (e) {
      debugPrint('Error sending message: $e');
      rethrow;
    }
  }

  // Mark messages as read
  Future<bool> markMessagesAsRead({
    List<int>? messageIds,
    int? senderId,
  }) async {
    debugPrint('=== Starting markMessagesAsRead ===');
    debugPrint('Message IDs: $messageIds, Sender ID: $senderId');
    
    try {
      if ((messageIds == null || messageIds.isEmpty) && senderId == null) {
        debugPrint('❌ No message IDs or sender ID provided to mark as read');
        return false;
      }

      final headers = await _getHeaders();
      final body = <String, dynamic>{};
      
      if (messageIds != null && messageIds.isNotEmpty) {
        body['message_ids'] = messageIds;
      }
      if (senderId != null) {
        body['sender_id'] = senderId;
      }

      debugPrint('Marking messages as read: $body');
      final url = '${ApiService.baseUrl}/api/v1/chat/messages/read';
      debugPrint('Making request to: $url');
      
      final response = await http.post(
        Uri.parse(url),
        headers: {
          ...headers,
          'Content-Type': 'application/json',
        },
        body: json.encode(body),
      ).timeout(const Duration(seconds: _timeout));

      debugPrint('Mark as read response: ${response.statusCode} ${response.body}');
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final success = data['status'] == 'success';
        if (success) {
          debugPrint('✅ Successfully marked messages as read');
        } else {
          debugPrint('❌ Failed to mark messages as read: ${data['message']}');
        }
        return success;
      } else {
        debugPrint('❌ Failed to mark messages as read: ${response.statusCode}');
        return false;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error marking messages as read: $e');
      debugPrint('Stack trace: $stackTrace');
      return false;
    } finally {
      debugPrint('=== Finished markMessagesAsRead ===\n');
    }
  }

  /// Deletes a specific message by ID
  Future<bool> deleteMessage(int messageId) async {
    debugPrint('=== Starting deleteMessage ===');
    debugPrint('Message ID: $messageId');
    
    try {
      final headers = await _getHeaders();
      
      debugPrint('Deleting message with ID: $messageId');
      final url = '${ApiService.baseUrl}/api/v1/chat/messages/$messageId';
      debugPrint('Making request to: $url');
      
      final response = await http.delete(
        Uri.parse(url),
        headers: {
          ...headers,
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: _timeout));

      debugPrint('Delete message response: ${response.statusCode} ${response.body}');
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final success = data['status'] == 'success';
        if (success) {
          debugPrint('✅ Successfully deleted message');
          return true;
        } else {
          debugPrint('❌ Failed to delete message: ${data['message']}');
          // If the server returns success: false but with 200 status code
          // and a message indicating the message was already deleted
          if (data['message']?.toString().toLowerCase().contains('not found') ?? false) {
            debugPrint('⚠️ Message already deleted or not found');
            return true; // Consider it a success since the end state is the same
          }
          throw Exception(data['message'] ?? 'Failed to delete message');
        }
      } else if (response.statusCode == 404) {
        debugPrint('⚠️ Message not found or already deleted');
        // Return true since the end goal (message being deleted) is already achieved
        return true;
      } else {
        final errorMsg = 'Failed to delete message (${response.statusCode})';
        debugPrint('❌ $errorMsg');
        throw Exception(errorMsg);
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error deleting message: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    } finally {
      debugPrint('=== Finished deleteMessage ===\n');
    }
  }

  /// Clears all messages in a conversation with a specific user
  Future<bool> clearChatHistory(int otherUserId) async {
    debugPrint('=== Starting clearChatHistory ===');
    debugPrint('Other User ID: $otherUserId');
    
    try {
      final headers = await _getHeaders();
      
      debugPrint('Clearing chat history with user ID: $otherUserId');
      
      // Try to clear the chat history directly without checking conversations first
      // This handles cases where the conversation might not be in the cached list
      // but still exists on the server
      final url = '${ApiService.baseUrl}/api/v1/chat/clear';
      debugPrint('Making request to: $url');
      
      final response = await http.post(
        Uri.parse(url),
        headers: {
          ...headers,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'other_user_id': otherUserId,
        }),
      ).timeout(const Duration(seconds: _timeout));

      debugPrint('Clear chat history response: ${response.statusCode} ${response.body}');
      
      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          if (data is Map<String, dynamic>) {
            final success = data['status'] == 'success' || 
                          data['message']?.toLowerCase().contains('cleared') == true;
            if (success) {
              debugPrint('✅ Successfully cleared chat history');
              return true;
            } else {
              debugPrint('❌ Failed to clear chat history: ${data['message'] ?? 'Unknown error'}');
              return false;
            }
          }
          // If we can't parse the response but got 200, assume success
          debugPrint('✅ Successfully cleared chat history (no response body)');
          return true;
        } catch (e) {
          debugPrint('✅ Successfully cleared chat history (error parsing response: $e)');
          return true; // Assume success if we can't parse the response but got 200
        }
      } else if (response.statusCode == 404) {
        debugPrint('❌ Conversation not found');
        throw Exception('No active conversation found with this user');
      } else {
        debugPrint('❌ Failed to clear chat history: ${response.statusCode}');
        throw Exception('Failed to clear chat history');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error clearing chat history: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    } finally {
      debugPrint('=== Finished clearChatHistory ===\n');
    }
  }
}
