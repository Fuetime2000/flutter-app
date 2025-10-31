import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
// Removed unused import
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/config/app_config.dart';
import 'package:fuetime_app/utils/jwt_utils.dart';
import 'package:fuetime_app/utils/logger.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final bool isAuthError;

  ApiException({
    required this.statusCode,
    required this.message,
    this.isAuthError = false,
  });

  @override
  String toString() => message;
}

class ApiService {
  // Debug endpoint for token verification
  static const String debugTokenVerifyEndpoint = '/api/v1/debug/verify-token';
  
  // Singleton pattern
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  
  String? _authToken;
  final _httpClient = http.Client();
  static final _refreshController = StreamController<bool>.broadcast();
  static bool _isRefreshing = false;
  
  ApiService._internal() {
    _loadToken();
  }
  
  // Getter for auth state changes
  static Stream<bool> get onAuthStateChanged => _refreshController.stream;
  
  // Set auth token
  Future<void> setAuthToken(String? token) async {
    _authToken = token;
    if (token != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      _refreshController.add(true); // Notify listeners of auth state change
    } else {
      _refreshController.add(false); // Notify listeners of sign out
    }
  }

  static String get baseUrl => AppConfig.baseUrl;
  // Wallet endpoints
  static const String walletEndpoint = '/api/v1/wallet';
  static const String walletAddMoneyEndpoint = '/api/v1/wallet/add-money';
  static const String walletCreateOrderEndpoint = '/api/v1/wallet/create-order';
  static const String walletVerifyPaymentEndpoint = '/api/v1/wallet/verify-payment';
  static const String walletDeductCallEndpoint = '/api/v1/wallet/deduct-call';
  
  // Call endpoints
  static const String callEndpoint = '/api/v1/call';
  // Job Request endpoints
  static const String jobRequestEndpoint = '/api/v1/jobs'; // Base endpoint for job operations
  static const String jobRequestsBase = '/api/v1/job-requests'; // Base endpoint for job requests
  
  /// Creates a new job request
  ///
  /// [jobId] The ID of the job being requested
  /// [clientId] The ID of the job poster
  /// [workerId] The ID of the user requesting the job
  /// [message] Optional message from the worker
  ///
  /// Returns the created job request or throws an exception
  Future<Map<String, dynamic>> requestJob({
    required String jobId,
    required String clientId,
    required String workerId,
    String? message,
  }) async {
    try {
      // Use the correct endpoint for applying to a job
      final url = Uri.parse('${AppConfig.baseUrl}/api/v1/jobs/$jobId/apply');
      
      // Prepare the request body
      final Map<String, dynamic> body = {
        'client_id': clientId,
        'worker_id': workerId,
      };
      
      // Add message if provided
      if (message != null && message.isNotEmpty) {
        body['message'] = message;
      }
      
      AppLogger.debug('Sending job application to: $url');
      AppLogger.debug('Request body: $body');
      
      // Get headers with authentication
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';
      
      final response = await _httpClient.post(
        url,
        headers: headers,
        body: jsonEncode(body),
      );
      
      // Handle the response
      final responseData = _handleResponse(response);
      
      // Check for success response (handling different possible success formats)
      final bool isSuccess = responseData['success'] == true || 
                           responseData['status'] == 'success' ||
                           responseData.containsKey('id');
      
      if (isSuccess) {
        // Return the job data if available, otherwise return the full response
        AppLogger.debug('Job request successful: ${responseData.toString()}');
        return (responseData['data'] ?? responseData) as Map<String, dynamic>;
      } else {
        // Extract error message from response or use a default message
        final errorMessage = responseData['message'] ?? 
                            responseData['error'] ?? 
                            'Failed to apply for job';
        
        AppLogger.error('Job request failed: $errorMessage');
        throw ApiException(
          statusCode: response.statusCode,
          message: errorMessage,
        );
      }
    } catch (e) {
      AppLogger.error('Error in requestJob: $e');
      rethrow;
    }
  }
  
  /// Updates the status of a job request
  /// 
  /// [requestId] The ID of the job request to update
  /// [status] The new status (accepted, rejected, or cancelled)
  /// [rejectionReason] Optional reason for rejection (required if status is 'rejected')
  /// 
  /// Returns a map containing the updated job request or throws an exception
  Future<Map<String, dynamic>> updateJobRequestStatus({
    required String requestId,
    required String status,
    String? rejectionReason,
  }) async {
    try {
      // Construct the URL for updating job request status
      final url = Uri.parse('${AppConfig.baseUrl}$jobRequestsBase/$requestId/status');
      
      // Prepare the request body
      final body = <String, dynamic>{
        'status': status,
        if (rejectionReason != null) 'rejection_reason': rejectionReason,
      };
      
      // Get headers with authentication
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';
      
      AppLogger.debug('Updating job request status: $url');
      AppLogger.debug('Request body: $body');
      
      // Try PUT method first (RESTful standard for updates), fallback to POST if needed
      final response = await _httpClient.put(
        url,
        headers: headers,
        body: jsonEncode(body),
      );

      // Enhanced logging
      AppLogger.debug('Response status: ${response.statusCode}');
      AppLogger.debug('Response headers: ${response.headers}');
      AppLogger.debug('Response body: ${response.body}');

      final responseData = jsonDecode(utf8.decode(response.bodyBytes));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return responseData;
      } else {
        // Improved error message
        final errorMessage = responseData['message'] ?? 'Failed to update job request status';
        AppLogger.error('Failed to update job request $requestId. Status: ${response.statusCode}, Message: $errorMessage');
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Failed to update job request $requestId: $errorMessage',
          isAuthError: response.statusCode == 401 || response.statusCode == 403,
        );
      }
    } on SocketException {
      throw const SocketException('No internet connection');
    } on FormatException {
      throw const FormatException('Invalid response from server');
    } catch (e) {
      debugPrint('Error updating job request status: $e');
      rethrow;
    }
  }
  
  /// Fetches all job requests sent by the current user
  /// 
  /// Returns a list of job requests or throws an exception
  Future<List<Map<String, dynamic>>> getSentJobRequests() async {
    try {
      // Construct the URL for fetching sent job requests
      final url = Uri.parse('${AppConfig.baseUrl}$jobRequestsBase/sent');
      
      final headers = await _getAuthHeaders();
      
      AppLogger.debug('Fetching sent job requests: $url');
      
      final response = await _httpClient.get(url, headers: headers);
      
      AppLogger.debug('Response status: ${response.statusCode}');
      AppLogger.debug('Response body: ${response.body}');
      
      final responseData = jsonDecode(utf8.decode(response.bodyBytes));
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Extract the list of job requests from the response
        final data = responseData['data'] ?? responseData;
        if (data is List) {
          return List<Map<String, dynamic>>.from(data);
        } else if (data is Map && data['requests'] != null) {
          return List<Map<String, dynamic>>.from(data['requests']);
        }
        return [];
      } else {
        final errorMessage = responseData['message'] ?? 'Failed to fetch sent job requests';
        AppLogger.error('Failed to fetch sent job requests. Status: ${response.statusCode}, Message: $errorMessage');
        throw ApiException(
          statusCode: response.statusCode,
          message: errorMessage,
          isAuthError: response.statusCode == 401 || response.statusCode == 403,
        );
      }
    } on SocketException {
      throw const SocketException('No internet connection');
    } on FormatException {
      throw const FormatException('Invalid response from server');
    } catch (e) {
      debugPrint('Error fetching sent job requests: $e');
      rethrow;
    }
  }
  
  // API Endpoints
  static const String userProfileEndpoint = '/api/v1/user/';
  static const String portfolioEndpoint = '/api/v1/portfolio';
  static const String userReviewsEndpoint = '/api/v1/users/';
  static const String registerEndpoint = '/api/v1/auth/register';
  static const String loginEndpoint = '/api/v1/auth/login';
  static const String profilesEndpoint = '/api/v1/profiles';
  static const String userSearchEndpoint = '/api/v1/users/search';
  
  // Job Posting Endpoints
  static const String jobsEndpoint = '/api/v1/jobs';
  static const String jobDetailEndpoint = '/api/v1/jobs';
  static const String jobApplyEndpoint = '/api/v1/jobs/apply';
  
  // Verification endpoints
  static const String verificationStatusEndpoint = '/api/v1/verify/status';
  static const String requestVerificationEndpoint = '/api/v1/verify/request';
  static const String updateVerificationEndpoint = '/api/v1/verify/update';
  
  // HTTP client with timeout and retry logic
  final http.Client _client = http.Client();
  
  // Refresh the access token using refresh token
  Future<bool> _refreshToken() async {
    if (_isRefreshing) {
      // If already refreshing, wait for it to complete
      return _refreshController.stream.firstWhere((_) => true);
    }
    
    _isRefreshing = true;
    AppLogger.debug('Attempting to refresh access token');
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      
      if (refreshToken == null || refreshToken.isEmpty) {
        AppLogger.warning('No refresh token available');
        _refreshController.add(false);
        return false;
      }
      
      // Clear the current token to prevent using an expired one
      token = null;
      
      final response = await _client.post(
        Uri.parse('$baseUrl/api/v1/auth/refresh'),
        headers: {
          'Content-Type': 'application/json',
          'X-Refresh-Token': refreshToken, // Using custom header instead of Authorization
        },
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final newToken = data['token'];
        final newRefreshToken = data['refreshToken'] ?? refreshToken;
        
        if (newToken != null && newToken.isNotEmpty) {
          // Save the new tokens
          await prefs.setString('token', newToken);
          if (newRefreshToken != refreshToken) {
            await prefs.setString('refresh_token', newRefreshToken);
            AppLogger.debug('Received new refresh token');
          }
          
          // Update the in-memory token
          token = newToken;
          AppLogger.debug('Successfully refreshed access token');
          _refreshController.add(true);
          return true;
        } else {
          AppLogger.warning('Received empty or invalid token in refresh response');
        }
      } else {
        // If refresh fails, clear the tokens to force re-authentication
        if (response.statusCode == 401) {
          AppLogger.warning('Refresh token rejected, clearing tokens');
          await prefs.remove('token');
          await prefs.remove('refresh_token');
          token = null;
        }
        AppLogger.warning('Failed to refresh token: ${response.statusCode} - ${response.body}');
      }
      
      _refreshController.add(false);
      return false;
    } catch (e, stackTrace) {
      AppLogger.error('Error refreshing token', error: e, stackTrace: stackTrace);
      _refreshController.add(false);
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  static String? token;

  Future<void> _loadToken() async {
    AppLogger.debug('Loading authentication token');
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // First try to get the token as a string
      token = prefs.getString('token');
      AppLogger.debug('Token loaded from SharedPreferences: ${token != null ? '[HIDDEN]' : 'null'}');
      
      // If that fails, try to get it as dynamic and convert to string
      if (token == null) {
        AppLogger.debug('Trying to get token as dynamic...');
        final dynamic tokenValue = prefs.get('token');
        AppLogger.debug('Raw token value type: ${tokenValue?.runtimeType}');
        
        if (tokenValue != null) {
          token = tokenValue.toString();
          AppLogger.debug('Converted token to string');
          
          // Save it back as a string for future use
          await prefs.setString('token', token!);
          AppLogger.debug('Saved token as string');
        }
      }
      
      // Validate token format if we have one
      if (token != null && !JwtUtils.isValidTokenFormat(token)) {
        AppLogger.warning('Invalid token format detected, clearing token');
        await prefs.remove('token');
        token = null;
      }
      
      AppLogger.debug('Token loading completed');
    } catch (e, stackTrace) {
      AppLogger.error('Error loading token', error: e, stackTrace: stackTrace);
      token = null;
      rethrow;
    }
  }

  // Verification methods
  
  /// Get the verification status of the current user
  Future<Map<String, dynamic>> getVerificationStatus() async {
    try {
      final headers = await _getAuthHeaders();
      final response = await _client.get(
        Uri.parse('$baseUrl$verificationStatusEndpoint'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.error('Error getting verification status', error: e);
      rethrow;
    }
  }
  
  /// Request verification for the current user
  /// [documentType] - Type of document (e.g., 'aadhaar', 'pan', 'passport', 'driving_license')
  /// [documentNumber] - Document number
  /// [documentPhoto] - Optional base64 encoded image of the document
  Future<Map<String, dynamic>> requestVerification({
    required String documentType,
    required String documentNumber,
    String? documentPhoto,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';
      
      final body = {
        'document_type': documentType,
        'document_number': documentNumber,
        if (documentPhoto != null) 'document_photo': documentPhoto,
      };
      
      final response = await _client.post(
        Uri.parse('$baseUrl$requestVerificationEndpoint'),
        headers: headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.error('Error requesting verification', error: e);
      rethrow;
    }
  }
  
  /// Update verification status (Admin only)
  /// [userId] - ID of the user to update
  /// [status] - New verification status
  /// [reason] - Optional reason for the update
  Future<Map<String, dynamic>> updateVerificationStatus({
    required String userId,
    required bool status,
    String? reason,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';
      
      final body = {
        'user_id': userId,
        'status': status,
        if (reason != null) 'reason': reason,
      };
      
      final response = await _client.post(
        Uri.parse('$baseUrl$updateVerificationEndpoint'),
        headers: headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.error('Error updating verification status', error: e);
      rethrow;
    }
  }
  
  /// Updates user information
  /// [userData] should be a map containing the fields to update (e.g., {'full_name': 'New Name'})
  Future<Map<String, dynamic>> updateUserInfo(Map<String, dynamic> userData) async {
    try {
      AppLogger.debug('Updating user info with data: $userData');
      
      // Get auth headers first to ensure we have a valid token
      final authHeaders = await _getAuthHeaders();
      AppLogger.debug('Auth headers: ${authHeaders.keys}');
      
      // Use the account endpoint for updating user information
      final url = Uri.parse('$baseUrl$accountEndpoint');
      AppLogger.debug('Sending PATCH request to: $url');
      
      // Use PATCH instead of PUT as it's more appropriate for partial updates
      final response = await _client.patch(
        url,
        headers: {
          ...authHeaders,
          'Content-Type': 'application/json',
        },
        body: jsonEncode(userData),
      );

      AppLogger.debug('Response status: ${response.statusCode}');
      AppLogger.debug('Response headers: ${response.headers}');
      AppLogger.debug('Response body: ${response.body}');

      // Handle non-200 responses
      if (response.statusCode != 200) {
        throw Exception('Server returned status code ${response.statusCode}');
      }

      // Try to parse the response
      try {
        final responseData = jsonDecode(response.body);
        
        if (responseData is! Map<String, dynamic>) {
          throw Exception('Expected a JSON object but got: ${response.body}');
        }
        
        if (responseData['success'] == true || responseData['status'] == 'success') {
          AppLogger.debug('Successfully updated user info');
          return responseData['data'] ?? responseData;
        } else {
          throw Exception(responseData['message'] ?? responseData['error'] ?? 'Failed to update user information');
        }
      } catch (e) {
        log('Error parsing response: $e');
        throw Exception('Invalid response format from server: ${response.body}');
      }
    } catch (e) {
      AppLogger.error('Error in updateUserInfo', error: e);
      rethrow;
    }
  }

  /// Returns the full URL for a profile image
  /// Handles different URL formats and adds proper error handling
  static String getProfileImageUrl(String? imagePath) {
    // A helper to construct the full URL for a profile image
    try {
      if (imagePath == null || imagePath.isEmpty) {
        return ''; // Return empty string for null or empty paths
      }

      // If the path is already a full URL, return it as is
      if (imagePath.startsWith('http')) {
        return imagePath;
      }

      // Extract the filename from the path, regardless of its structure
      final filename = imagePath.split('/').last;

      // Construct the URL with the correct static files endpoint
      final url = Uri.parse('$baseUrl/static/uploads/$filename');
      AppLogger.debug('getProfileImageUrl: Constructed final URL: $url');
      return url.toString();

    } catch (e) {
      AppLogger.error('Error in getProfileImageUrl', error: e);
      return '';
    }
  }
  
  // Wallet methods
  Future<Map<String, dynamic>> getWalletInfo({int limit = 10, int offset = 0}) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$walletEndpoint?limit=$limit&offset=$offset'),
        headers: await _getAuthHeaders(),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data'] ?? {};
      } else {
        throw Exception(responseData['message'] ?? 'Failed to get wallet info');
      }
    } catch (e) {
      AppLogger.error('Error getting wallet info', error: e);
      rethrow;
    }
  }
  
  Future<Map<String, dynamic>> addMoneyToWallet(double amount, String description) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$walletAddMoneyEndpoint'),
        headers: await _getAuthHeaders(),
        body: jsonEncode({
          'amount': amount,
          'description': description,
        }),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data'] ?? {};
      } else {
        throw Exception(responseData['message'] ?? 'Failed to add money to wallet');
      }
    } catch (e) {
      AppLogger.error('Error adding money to wallet', error: e);
      rethrow;
    }
  }
  
  Future<Map<String, dynamic>> createWalletOrder(double amount) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$walletCreateOrderEndpoint'),
        headers: await _getAuthHeaders(),
        body: jsonEncode({
          'amount': amount,
        }),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data'] ?? {};
      } else {
        throw Exception(responseData['message'] ?? 'Failed to create wallet order');
      }
    } catch (e) {
      AppLogger.error('Error creating wallet order', error: e);
      rethrow;
    }
  }
  
  /// Verifies a payment with Razorpay and updates the wallet balance
  /// Returns a map with 'success' boolean and 'message' string
  Future<Map<String, dynamic>> verifyPayment({
    required String paymentId,
    required String orderId,
    required String signature,
    required double amount,
  }) async {
    try {
      // Prepare the request payload with all required fields
      final payload = {
        'payment_id': paymentId,
        'order_id': orderId,
        'signature': signature,
        'razorpay_payment_id': paymentId,
        'razorpay_order_id': orderId,
        'razorpay_signature': signature,
        'amount': amount, // Add the required amount field
      };
      
      AppLogger.debug('Sending payment verification request with payload: $payload');
      
      final response = await _client.post(
        Uri.parse('$baseUrl$walletVerifyPaymentEndpoint'),
        headers: {
          ...await _getAuthHeaders(),
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return {
          'success': true,
          'message': responseData['message'] ?? 'Payment verified successfully',
          'balance': responseData['data']?['balance'],
        };
      } else {
        return {
          'success': false,
          'message': responseData['message'] ?? 'Payment verification failed',
        };
      }
    } catch (e) {
      AppLogger.error('Error verifying payment', error: e);
      return {
        'success': false,
        'message': 'Failed to verify payment. Please try again.',
      };
    }
  }
  
  /// Deduct money from wallet for call charges
  Future<Map<String, dynamic>> deductFromWallet(double amount) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$walletDeductCallEndpoint'),
        headers: await _getHeaders(),
        body: jsonEncode({'amount': amount}),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return {
          'success': true,
          'message': responseData['message'] ?? 'Amount deducted successfully',
          'balance': responseData['data']?['balance'],
        };
      } else {
        return {
          'success': false,
          'message': responseData['message'] ?? 'Failed to deduct amount',
        };
      }
    } catch (e) {
      AppLogger.error('Error deducting from wallet', error: e);
      return {
        'success': false,
        'message': 'Failed to deduct amount. Please try again.',
      };
    }
  }
  

  
  // Account management endpoints
  static const String accountEndpoint = '/api/v1/account';
  static const String changePasswordEndpoint = '/api/v1/account/password';
  static const String deactivateAccountEndpoint = '/api/v1/account/deactivate';
  static const String notificationsEndpoint = '/api/v1/account/notifications';
  static const String refreshTokenEndpoint = '/api/v1/auth/token/refresh';
  
  // Search endpoint
  static const String searchEndpoint = '/api/search';

  // Chat endpoints
  static const String chatMessagesEndpoint = '/api/v1/chat/messages';
  static const String sendMessageEndpoint = '/api/v1/chat/send';
  static const String chatListEndpoint = '/api/v1/chat/conversations';

  // Saved and Report User endpoints
  static const String saveUserEndpoint = '/api/v1/save-user';
  static const String getSavedUsersEndpoint = '/api/v1/saved-users';
  static const String reportUserEndpoint = '/api/v1/report-user';
  static const String checkSavedStatusEndpoint = '/api/v1/check-saved-status';
  
  // Refresh access token using refresh token
  Future<Map<String, dynamic>> refreshToken(String refreshToken) async {
    try {
      final url = Uri.parse('$baseUrl$refreshTokenEndpoint');
      
      AppLogger.debug('Refreshing token with refresh token: [HIDDEN]');
      
      final response = await _client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'refresh': refreshToken,
        }),
      );

      AppLogger.debug('Token refresh response status: ${response.statusCode}');
      AppLogger.debug('Response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);
        
        // Handle different response formats
        if (responseData['access'] != null) {
          return {
            'success': true,
            'tokens': {
              'access_token': responseData['access'],
              'refresh_token': responseData['refresh'] ?? refreshToken,
            },
          };
        } else if (responseData['tokens'] != null) {
          return {
            'success': true,
            'tokens': {
              'access_token': responseData['tokens']['access_token'],
              'refresh_token': responseData['tokens']['refresh_token'] ?? refreshToken,
            },
          };
        } else if (responseData['data'] != null && responseData['data']['tokens'] != null) {
          return {
            'success': true,
            'tokens': {
              'access_token': responseData['data']['tokens']['access'] ?? responseData['data']['tokens']['access_token'],
              'refresh_token': responseData['data']['tokens']['refresh'] ?? responseData['data']['tokens']['refresh_token'] ?? refreshToken,
            },
          };
        }
      }
      
      return {
        'success': false, 
        'message': 'Failed to refresh token. Status: ${response.statusCode}',
        'status_code': response.statusCode,
        'response': response.body,
      };
    } catch (e, stackTrace) {
      AppLogger.error('Error refreshing token', error: e, stackTrace: stackTrace);
      return {
        'success': false, 
        'message': 'Error refreshing token: ${e.toString()}',
        'error': e,
      };
    }
  }

  // Get auth headers with token and user ID verification
  Future<Map<String, String>> _getAuthHeaders() async {
    AppLogger.debug('Getting authentication headers');
    
    try {
      // Load token if not already loaded
      if (token == null) {
        AppLogger.debug('Token is null, loading from storage...');
        await _loadToken();
      }
      
      // If we still don't have a token, throw an exception
      if (token == null || token!.isEmpty) {
        AppLogger.warning('No authentication token found');
        throw ApiException(
          statusCode: 401,
          message: 'No authentication token available',
          isAuthError: true,
        );
      }
      
      // Verify token format (basic validation)
      if (!JwtUtils.isValidTokenFormat(token)) {
        AppLogger.warning('Invalid token format');
        // Clear invalid token
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('token');
        token = null;
        
        throw ApiException(
          statusCode: 401,
          message: 'Invalid token format. Please log in again.',
          isAuthError: true,
        );
      }
      
      // Check if token is expired or about to expire (within 30 minutes for better stability)
      final isExpired = JwtUtils.isTokenExpired(token);
      final tokenExpiration = JwtUtils.getTokenExpiration(token);
      final isAboutToExpire = tokenExpiration != null &&
          tokenExpiration.difference(DateTime.now()).inMinutes < 30;
      
      AppLogger.debug('Token expiration check - isExpired: $isExpired, isAboutToExpire: $isAboutToExpire');
      if (tokenExpiration != null) {
        AppLogger.debug('Token expires at: ${tokenExpiration.toIso8601String()} (${tokenExpiration.difference(DateTime.now()).inMinutes} minutes remaining)');
      }
      
      // Only refresh if token is actually expired, not just about to expire
      if (isExpired) {
        AppLogger.debug('Access token expired, attempting to refresh...');

        // If we're already refreshing, wait for that to complete
        if (_isRefreshing) {
          AppLogger.debug('Refresh already in progress, waiting...');
          try {
            final refreshSuccess = await _refreshController.stream
                .timeout(const Duration(seconds: 10))
                .firstWhere((_) => true);
                
            if (!refreshSuccess) {
              throw ApiException(
                statusCode: 401,
                message: 'Session expired. Please log in again.',
                isAuthError: true,
              );
            }
          } on TimeoutException {
            AppLogger.warning('Token refresh timed out');
            throw ApiException(
              statusCode: 408,
              message: 'Request timeout. Please try again.',
              isAuthError: true,
            );
          }
        } else {
          // Attempt to refresh the token
          final refreshSuccess = await _refreshToken();
          if (!refreshSuccess) {
            // Clear tokens if refresh failed
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove('token');
            await prefs.remove('refresh_token');
            token = null;
            
            throw ApiException(
              statusCode: 401,
              message: 'Session expired. Please log in again.',
              isAuthError: true,
            );
          }
        }
      }
      
      // At this point, we should have a valid token
      if (token == null || token!.isEmpty) {
        AppLogger.error('No valid token available after refresh attempt');
        throw ApiException(
          statusCode: 401,
          message: 'Authentication failed. Please log in again.',
          isAuthError: true,
        );
      }
      
      // Extract user ID from token
      final userId = JwtUtils.getUserId(token);
      if (userId == null) {
        if (kDebugMode) {
          print('Could not extract user ID from token');
        }
        throw ApiException(
          statusCode: 401,
          message: 'Invalid token: Could not extract user ID',
          isAuthError: true,
        );
      }
      
      // Update stored user ID if different
      final prefs = await SharedPreferences.getInstance();
      
      // Get user_id with type safety
      dynamic rawUserId = prefs.get('user_id');
      String? storedUserId;
      
      // Handle different possible types for user_id
      if (rawUserId is String) {
        storedUserId = rawUserId;
      } else if (rawUserId is int) {
        storedUserId = rawUserId.toString();
        // Save it back as a string for future use
        await prefs.setString('user_id', storedUserId);
      } else if (rawUserId != null) {
        // Handle any other non-null type by converting to string
        storedUserId = rawUserId.toString();
        await prefs.setString('user_id', storedUserId);
      }
      
      final userIdStr = _safeToString(userId) ?? '';
      if (storedUserId == null || storedUserId != userIdStr) {
        if (kDebugMode) {
          print('Updating stored user ID to: $userIdStr');
        }
        await prefs.setString('user_id', userIdStr);
      }
      
      // Ensure userIdStr is not empty
      if (userIdStr.isEmpty) {
        throw ApiException(
          statusCode: 401,
          message: 'User ID is empty',
          isAuthError: true,
        );
      }
      
      // Create a new map with String keys and values
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        'X-User-Id': userIdStr,
        'Subject': userIdStr,
      };
      
      if (kDebugMode) {
        print('Auth headers prepared for user: $userIdStr');
      }
      
      // Verify headers before returning
      if (headers['Subject'] == null) {
        throw ApiException(
          statusCode: 500,
          message: 'Failed to set Subject header',
          isAuthError: true,
        );
      }
      
      return headers;
    } on ApiException {
      rethrow;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        print('Error getting auth headers: $e\n$stackTrace');
      }
      rethrow;
    }
  }
  
  // Get account information
  Future<Map<String, dynamic>> getAccountInfo() async {
    try {
      AppLogger.debug('Trying to fetch account info...');
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id');
      
      if (userId == null) {
        throw Exception('User ID not found in SharedPreferences');
      }
      
      // First try the account endpoint
      try {
        AppLogger.debug('Trying to fetch account info from: $baseUrl/api/v1/account');
        final response = await _client.get(
          Uri.parse('$baseUrl/api/v1/account'),
          headers: await _getHeaders(includeAuth: true),
        );

        AppLogger.debug('Account endpoint response status: ${response.statusCode}');
        AppLogger.debug('Account endpoint response body: ${response.body}');
        
        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          if (responseData is Map && responseData['data'] != null) {
            // Normalize the profile photo URL if it exists
            if (responseData['data'] is Map) {
              final userData = responseData['data'] as Map<String, dynamic>;
              if (userData['profile_photo'] != null && userData['profile_photo'].toString().contains('profile_pics/')) {
                userData['profile_photo'] = userData['profile_photo'].toString().replaceAll('profile_pics/', 'profile_photos/');
              }
              return userData;
            }
            return responseData['data'];
          }
          return responseData;
        }
      } catch (e) {
        AppLogger.error('Error fetching account info', error: e);
      }
      
      // Fallback to profiles endpoint
      try {
        AppLogger.debug('Trying to fetch profile for user: $userId');
        final response = await _client.get(
          Uri.parse('$baseUrl/api/v1/profiles/$userId'),
          headers: await _getHeaders(includeAuth: true),
        );
        
        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          return responseData['data'] ?? responseData;
        }
      } catch (e) {
        AppLogger.error('Error fetching profile', error: e);
      }
      
      // Final fallback to SharedPreferences
      AppLogger.debug('Falling back to SharedPreferences data');
      return {
        'id': userId,
        'email': prefs.getString('user_email'),
        'full_name': prefs.getString('user_full_name'),
        'user_type': prefs.getString('user_type'),
      };
    } catch (e) {
      AppLogger.error('Error in getAccountInfo', error: e);
      rethrow;
    }
  }
  
  // Update account information
  Future<Map<String, dynamic>> updateAccountInfo(Map<String, dynamic> updates) async {
    try {
      AppLogger.debug('Sending PATCH request to update account info: $updates');
      
      // Get auth headers first
      final authHeaders = await _getAuthHeaders();
      
      final response = await _client.patch(
        Uri.parse('$baseUrl$accountEndpoint'),
        headers: {
          ...authHeaders,
          'Content-Type': 'application/json',
        },
        body: jsonEncode(updates),
      );

      AppLogger.debug('Update account response: ${response.statusCode} - ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['message'] ?? 'Failed to update account information');
      }
    } catch (e) {
      AppLogger.error('Error in updateAccountInfo', error: e);
      rethrow;
    }
  }
  
  // Change password
  Future<bool> changePassword(String currentPassword, String newPassword) async {
    try {
      AppLogger.debug('Attempting to change password...');
      final headers = await _getAuthHeaders();
      AppLogger.debug('Auth headers obtained: ${headers.keys}');
      AppLogger.debug('Full auth headers: $headers');
      
      final url = Uri.parse('$baseUrl$changePasswordEndpoint');
      AppLogger.debug('Request URL: $url');
      
      final requestBody = jsonEncode({
        'current_password': currentPassword,
        'new_password': newPassword,
      });
      AppLogger.debug('Request body: $requestBody');
      
      final response = await _client.put(
        url,
        headers: headers,
        body: requestBody,
      );
      
      AppLogger.debug('Password change response: ${response.statusCode} - ${response.body}');
      AppLogger.debug('Response headers: ${response.headers}');
      
      // Handle different HTTP status codes with proper error messages
      if (response.statusCode == 401) {
        AppLogger.debug('401 Unauthorized - Token may be invalid or expired');
        // Check if we can refresh the token
        final prefs = await SharedPreferences.getInstance();
        final refreshToken = prefs.getString('refresh_token');
        if (refreshToken != null) {
          AppLogger.debug('Attempting to refresh token...');
          final refreshResult = await this.refreshToken(refreshToken);
          if (refreshResult['success'] == true) {
            AppLogger.debug('Token refreshed successfully, retrying password change...');
            // Retry with new token
            final newHeaders = await _getAuthHeaders();
            final retryResponse = await _client.put(
              url,
              headers: newHeaders,
              body: requestBody,
            );
            AppLogger.debug('Retry response: ${retryResponse.statusCode} - ${retryResponse.body}');
            
            // Handle retry response
            if (retryResponse.statusCode == 400) {
              final retryData = jsonDecode(retryResponse.body);
              final message = retryData['message'] ?? retryData['error'] ?? 'Invalid request';
              if (message.toLowerCase().contains('current password')) {
                throw Exception('Incorrect current password');
              } else if (message.toLowerCase().contains('password')) {
                throw Exception(message);
              } else {
                throw Exception('Failed to change password: $message');
              }
            } else if (retryResponse.statusCode == 200) {
              final retryResponseData = _handleResponse(retryResponse);
              return retryResponseData['status'] == 'success';
            } else {
              throw Exception('Failed to change password. Please try again.');
            }
          }
        }
        throw Exception('Session expired. Please login again.');
      } else if (response.statusCode == 400) {
        // Parse error message from response body
        try {
          final errorData = jsonDecode(response.body);
          final message = errorData['message'] ?? errorData['error'] ?? 'Invalid request';
          
          // Check for specific error types
          if (message.toLowerCase().contains('current password') || 
              message.toLowerCase().contains('incorrect password')) {
            throw Exception('Incorrect current password');
          } else if (message.toLowerCase().contains('weak') || 
                     message.toLowerCase().contains('strength')) {
            throw Exception('New password does not meet security requirements');
          } else if (message.toLowerCase().contains('same') || 
                     message.toLowerCase().contains('different')) {
            throw Exception('New password must be different from current password');
          } else if (message.toLowerCase().contains('length')) {
            throw Exception('Password must be at least 8 characters long');
          } else if (message.toLowerCase().contains('uppercase')) {
            throw Exception('Password must contain at least one uppercase letter');
          } else if (message.toLowerCase().contains('lowercase')) {
            throw Exception('Password must contain at least one lowercase letter');
          } else if (message.toLowerCase().contains('number') || 
                     message.toLowerCase().contains('digit')) {
            throw Exception('Password must contain at least one number');
          } else if (message.toLowerCase().contains('special')) {
            throw Exception('Password must contain at least one special character');
          } else {
            throw Exception(message);
          }
        } catch (e) {
          if (e.toString().contains('Exception:')) {
            rethrow; // Re-throw our custom exceptions
          }
          throw Exception('Invalid password change request');
        }
      } else if (response.statusCode == 403) {
        throw Exception('You do not have permission to change password');
      } else if (response.statusCode == 429) {
        throw Exception('Too many password change attempts. Please try again later.');
      } else if (response.statusCode >= 500) {
        throw Exception('Server error. Please try again later.');
      } else if (response.statusCode == 200) {
        final responseData = _handleResponse(response);
        if (responseData['status'] == 'success') {
          return true;
        } else {
          final message = responseData['message'] ?? 'Password change failed';
          throw Exception(message);
        }
      } else {
        throw Exception('Failed to change password. Please try again.');
      }
    } catch (e) {
      AppLogger.error('Error changing password', error: e);
      rethrow;
    }
  }
  
  // Deactivate account
  Future<bool> deactivateAccount({String? password}) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$deactivateAccountEndpoint'),
        headers: await _getAuthHeaders(),
        body: password != null ? jsonEncode({'password': password}) : null,
      );
      
      final responseData = _handleResponse(response);
      return responseData['status'] == 'success';
    } catch (e) {
      AppLogger.error('Error deactivating account', error: e);
      rethrow;
    }
  }
  
  // Get notification preferences
  Future<Map<String, dynamic>> getNotificationPreferences() async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$notificationsEndpoint'),
        headers: await _getAuthHeaders(),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data'] ?? {};
      } else {
        throw Exception(responseData['message'] ?? 'Failed to get notification preferences');
      }
    } catch (e) {
      AppLogger.error('Error getting notification preferences', error: e);
      rethrow;
    }
  }
  
  // Update notification preferences
  Future<Map<String, dynamic>> updateNotificationPreferences(Map<String, dynamic> preferences) async {
    try {
      final response = await _client.put(
        Uri.parse('$baseUrl$notificationsEndpoint'),
        headers: await _getAuthHeaders(),
        body: jsonEncode(preferences),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data'] ?? {};
      } else {
        throw Exception(responseData['message'] ?? 'Failed to update notification preferences');
      }
    } catch (e) {
      AppLogger.error('Error updating notification preferences', error: e);
      rethrow;
    }
  }
  
  // Search for professionals
  Future<List<Profile>> searchProfiles({
    String? query,
    String? category,
    String? location,
    double? minRating,
    int page = 1,
    int limit = 10,
    bool requireAuth = false,
  }) async {
    try {
      // Build query parameters
      final params = <String, dynamic>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      
      if (query != null && query.isNotEmpty) params['q'] = query;
      if (category != null && category.isNotEmpty) params['category'] = category;
      if (location != null && location.isNotEmpty) params['location'] = location;
      if (minRating != null) params['min_rating'] = minRating.toString();
      
      final uri = Uri.parse('$baseUrl$searchEndpoint').replace(
        queryParameters: params,
      );
      
      // Get headers with or without authentication based on requireAuth parameter
      final headers = await _getHeaders(includeAuth: requireAuth);
      
      // If authentication is required but no token is available, throw an exception
      if (requireAuth && !headers.containsKey('Authorization')) {
        throw Exception('Authentication required to perform this search');
      }
      
      // Make the request
      final response = await _client.get(
        uri,
        headers: headers,
      );
      
      final responseData = _handleResponse(response);
      
      if (responseData['status'] == 'success') {
        final List profilesJson = responseData['data'] ?? [];
        return profilesJson.map((json) => Profile.fromJson(json)).toList();
      } else {
        throw Exception(responseData['message'] ?? 'Failed to search profiles');
      }
    } catch (e) {
      AppLogger.error('Error searching profiles', error: e);
      rethrow;
    }
  }
  
  // Verify JWT token with debug endpoint
  Future<Map<String, dynamic>> verifyToken() async {
    try {
      AppLogger.debug('Verifying token with debug endpoint...');
      final response = await _client.get(
        Uri.parse('$baseUrl$debugTokenVerifyEndpoint'),
        headers: await _getAuthHeaders(),
      );
      
      AppLogger.debug('Token verification status: ${response.statusCode}');
      AppLogger.debug('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Token verification failed: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.error('Error verifying token', error: e);
      rethrow;
    }
  }
  
  // Helper method to handle API responses
  Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      // Log the response details for debugging
      AppLogger.debug('=== API Response ===');
      AppLogger.debug('Status: ${response.statusCode}');
      AppLogger.debug('URL: ${response.request?.url}');
      AppLogger.debug('Method: ${response.request?.method}');
      AppLogger.debug('Headers: ${response.headers}');
      
      // Log the full response body for debugging
      final responseBody = response.body;
      AppLogger.debug('Response body length: ${responseBody.length}');
      if (responseBody.length > 1000) {
        AppLogger.debug('Response body (first 1000 chars): ${responseBody.substring(0, 1000)}...');
      } else {
        AppLogger.debug('Response body: $responseBody');
      }
      
      // Check if the response is HTML instead of JSON
      final contentType = response.headers['content-type']?.toLowerCase() ?? '';
      if (contentType.contains('text/html') || 
          (response.body.trim().startsWith('<!DOCTYPE') || 
          response.body.trim().startsWith('<html'))) {
        // This is an HTML error page, not a JSON response
        AppLogger.error('ERROR: Received HTML response instead of JSON. This usually indicates a server error or misconfigured endpoint.');
        AppLogger.error('Response headers: ${response.headers}');
        
        // Try to extract error information from common HTML error pages
        String errorMessage = 'Server returned an HTML error page (${response.statusCode}). ';
        
        // Check for common error patterns in the HTML
        if (response.body.contains('404 Not Found')) {
          errorMessage += 'The requested endpoint was not found (404).';
        } else if (response.body.contains('500 Internal Server Error')) {
          errorMessage += 'Internal server error (500). Please try again later.';
        } else if (response.body.contains('403 Forbidden')) {
          errorMessage += 'Access forbidden (403). You may not have permission to access this resource.';
        } else if (response.body.contains('401 Unauthorized')) {
          errorMessage += 'Unauthorized (401). Please log in again.';
        } else {
          errorMessage += 'The server may be misconfigured or the endpoint may not exist.';
        }
        
        throw Exception(errorMessage);
      }

      // Process JSON response
      try {
        if (response.body.isEmpty) {
          return {'status': 'success', 'message': 'Empty response body'};
        }
        
        final dynamic jsonData = jsonDecode(response.body);
        
        // Log the parsed JSON structure for debugging
        AppLogger.debug('Parsed JSON response: $jsonData');
        
        if (jsonData is! Map) {
          return {
            'status': 'error',
            'message': 'Invalid response format: expected JSON object',
            'raw': response.body
          };
        }
        
        // Ensure the response has the expected structure with safe type handling
        AppLogger.debug('_handleResponse: About to create result map');
        AppLogger.debug('_handleResponse: jsonData[status] = ${jsonData['status']} (${jsonData['status']?.runtimeType})');
        AppLogger.debug('_handleResponse: jsonData[message] = ${jsonData['message']} (${jsonData['message']?.runtimeType})');
        
        final Map<String, dynamic> result = {
          'status': _safeToString(jsonData['status'])?.toLowerCase() ?? 'success',
          'message': _safeToString(jsonData['message']),
          'data': jsonData['data'] ?? jsonData,
        };
        
        AppLogger.debug('_handleResponse: Result map created successfully: $result');
        
        return result;
        
      } on FormatException catch (e) {
        // Handle JSON parsing errors
        AppLogger.debug('Error parsing JSON response: $e');
        return {
          'status': 'error',
          'message': 'Invalid response format: ${e.message}',
          'raw': response.body
        };
      } catch (e, stackTrace) {
      AppLogger.error('Error in _handleResponse', error: e, stackTrace: stackTrace);
        return {
          'status': 'error',
          'message': 'Failed to process response: ${e.toString()}',
          'raw': response.body
        };
      }
      
    } catch (e, stackTrace) {
      AppLogger.error('Error in _handleResponse:', error: e, stackTrace: stackTrace);
      return {
        'status': 'error',
        'message': 'Error processing response: ${e.toString()}',
      };
    }
  }
  
  // Helper method to safely convert any value to String
  String? _safeToString(dynamic value) {
    if (value == null) return null;
    try {
      return value.toString();
    } catch (e) {
      AppLogger.debug('Error converting value to string: $e, value: $value (${value.runtimeType})');
      return null;
    }
  }
  
  // Calculate distance between two locations
  Future<Map<String, dynamic>> calculateDistance({
    required String from,
    required String to,
    String unit = 'km',
    String format = 'full',
  }) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl/api/v1/calculate-distance').replace(
          queryParameters: {
            'from': from,
            'to': to,
            'unit': unit,
            'format': format,
          },
        ),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to calculate distance: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.debug('Error calculating distance: $e');
      rethrow;
    }
  }

  // Save or unsave a user
  Future<bool> saveUser(String userId, String action) async {
    print('=== saveUser: START ===');
    print('saveUser: userId = $userId (${userId.runtimeType})');
    print('saveUser: action = $action');
    
    try {
      // Ensure userId is a string
      final userIdStr = userId.toString();
      print('saveUser: Using userIdStr = $userIdStr');
      
      // Prepare the request
      final url = '$baseUrl$saveUserEndpoint';
      final headers = await _getAuthHeaders();
      final body = {
        'user_id': userIdStr,
        'action': action,
      };
      
      // Log request details
      print('=== REQUEST DETAILS ===');
      print('URL: $url');
      print('Method: POST');
      print('Headers: $headers');
      print('Body: $body');
      print('=======================');
      
      // Make the request
      print('saveUser: Sending request...');
      final stopwatch = Stopwatch()..start();
      final response = await _client.post(
        Uri.parse(url),
        headers: {
          ...headers,
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );
      stopwatch.stop();
      
      // Log response details
      final responseBody = response.body;
      print('=== RESPONSE DETAILS ===');
      print('Status: ${response.statusCode}');
      print('Time: ${stopwatch.elapsedMilliseconds}ms');
      print('Headers: ${response.headers}');
      print('Body: $responseBody');
      print('========================');
      
      // Handle the response
      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          final jsonData = jsonDecode(responseBody);
          print('saveUser: Parsed JSON: $jsonData');
          
          // Check for different possible success indicators
          final status = jsonData is Map ? jsonData['status']?.toString().toLowerCase() : null;
          final success = jsonData is Map ? jsonData['success'] : null;
          
          print('saveUser: status = $status, success = $success');
          
          if (status == 'success' || status == 'saved' || status == 'unsaved' || 
              success == true || success == 'true') {
            print('saveUser: Operation successful');
            return true;
          } else {
            final message = jsonData is Map ? jsonData['message']?.toString() ?? 'Unknown error' : 'Invalid response format';
            print('saveUser: Operation failed: $message');
            return false;
          }
        } catch (e, stackTrace) {
          print('saveUser: Error parsing JSON: $e');
          print('Stack trace: $stackTrace');
          
          // Fallback: Check if response body contains success indicators
          final lowerBody = responseBody.toLowerCase();
          if (lowerBody.contains('success') || lowerBody.contains('saved') || lowerBody.contains('true')) {
            print('saveUser: Operation successful (fallback check)');
            return true;
          }
          
          print('saveUser: Could not determine success from response');
          return false;
        }
      } else {
        // Handle error responses
        try {
          final jsonData = jsonDecode(responseBody);
          final message = jsonData is Map ? jsonData['message']?.toString() : 'Failed to $action user';
          print('saveUser: Server error (${response.statusCode}): $message');
        } catch (e) {
          print('saveUser: Failed to parse error response (${response.statusCode}): ${response.body}');
        }
        return false;
      }
    } catch (e, stackTrace) {
      print('=== saveUser: UNEXPECTED ERROR ===');
      print('Error: $e');
      print('Stack trace: $stackTrace');
      print('=================================');
      return false;
    } finally {
      print('=== saveUser: COMPLETED ===');
    }
  }

  // Get saved users
  Future<List<Profile>> getSavedUsers({int page = 1, int perPage = 20}) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$getSavedUsersEndpoint?page=$page&per_page=$perPage'),
        headers: await _getAuthHeaders(),
      );
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        final List usersJson = responseData['data'] ?? [];
        AppLogger.debug('getSavedUsers: Received ${usersJson.length} users from API.');
        AppLogger.debug('getSavedUsers: Raw user data: ${jsonEncode(usersJson)}');
        
        final profiles = usersJson.map((json) => Profile.fromJson(json)).toList();
        
        // Log education data for each profile
        for (var profile in profiles) {
          AppLogger.debug('Parsed profile ${profile.id}: Education - \'${profile.education}\'');
        }
        
        return profiles;
      } else {
        throw Exception(responseData['message'] ?? 'Failed to get saved users');
      }
    } catch (e) {
      AppLogger.error('Error getting saved users', error: e);
      rethrow;
    }
  }

  // Report a user
  Future<bool> reportUser(String userId, String reason, {String? description}) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$reportUserEndpoint'),
        headers: await _getAuthHeaders(),
        body: jsonEncode({
          'user_id': int.parse(userId),
          'reason': reason,
          if (description != null) 'description': description,
        }),
      );
      final responseData = _handleResponse(response);
      return responseData['status'] == 'success';
    } catch (e) {
      AppLogger.error('Error reporting user', error: e);
      rethrow;
    }
  }

  // Check if a user is saved
  Future<bool> checkSavedStatus(String userId) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$checkSavedStatusEndpoint?user_id=$userId'),
        headers: await _getAuthHeaders(),
      );
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data']?['is_saved'] ?? false;
      } else {
        return false;
      }
    } catch (e) {
      AppLogger.error('Error checking saved status', error: e);
      return false;
    }
  }

  // Get distance to a specific user
  Future<String?> getDistanceToUser(String targetUserId) async {
    try {
      // Get current user's location
      final prefs = await SharedPreferences.getInstance();
      final currentLocation = prefs.getString('current_location');
      
      if (currentLocation == null) {
        AppLogger.debug('Current location not available');
        return null;
      }

      // Get target user's location
      final targetProfile = await getUserProfile(targetUserId);
      final targetLocation = targetProfile['currentLocation'] ?? targetProfile['location'];
      
      if (targetLocation == null) {
        AppLogger.debug('Target user location not available');
        return null;
      }

      // Calculate distance
      final result = await calculateDistance(
        from: currentLocation,
        to: targetLocation,
        format: 'simple',
      );

      return result['distance_display'] as String?;
    } catch (e) {
      AppLogger.error('Error getting distance to user', error: e);
      return null;
    }
  }

  // Search for users
  Future<List<Profile>> searchUsers(String query) async {
    try {
      final uri = Uri.parse('$baseUrl$userSearchEndpoint').replace(
        queryParameters: {'query': query},
      );

      final headers = await _getHeaders(includeAuth: true);
      final response = await _client.get(uri, headers: headers);

      final responseData = _handleResponse(response);

      if (responseData['status'] == 'success') {
        final List usersJson = responseData['data'] ?? [];
        return usersJson.map((json) => Profile.fromJson(json)).toList();
      } else {
        throw Exception(responseData['message'] ?? 'Failed to search users');
      }
    } catch (e) {
      AppLogger.error('Error searching users', error: e);
      rethrow;
    }
  }
  
  // Get user profile
  Future<Map<String, dynamic>> getUserProfile(String userId) async {
    try {
      final url = Uri.parse('$baseUrl$userProfileEndpoint$userId');
      AppLogger.debug('=== GET USER PROFILE DEBUG ===');
      AppLogger.debug('Fetching user profile from: $url');
      
      final headers = await _getHeaders();
      AppLogger.debug('Request headers: $headers');
      
      AppLogger.debug('Sending GET request to: $url');
      final stopwatch = Stopwatch()..start();
      final response = await _client.get(url, headers: headers);
      stopwatch.stop();
      
      AppLogger.debug('Response received in ${stopwatch.elapsedMilliseconds}ms');
      AppLogger.debug('Response status: ${response.statusCode}');
      AppLogger.debug('Response headers: ${response.headers}');
      
      // Log the first 1000 characters of the response body
      final responseBody = response.body;
      AppLogger.debug('Response body (first 1000 chars): ${responseBody.length > 1000 ? responseBody.substring(0, 1000) + '...' : responseBody}');
      
      if (response.statusCode == 200) {
        AppLogger.debug('Parsing JSON response...');
        final data = jsonDecode(response.body);
        AppLogger.debug('Successfully parsed JSON. Type: ${data.runtimeType}');
        
        // Log the complete response structure
        AppLogger.debug('\n=== COMPLETE RESPONSE STRUCTURE ===');
        final jsonString = jsonEncode(data);
        AppLogger.debug(jsonString); // Print the complete JSON as a string
        AppLogger.debug('==================================\n');
        
        // Also print the structure in a more readable format
        AppLogger.debug('\n=== RESPONSE STRUCTURE (FORMATTED) ===');
        _printJsonStructure(data, maxDepth: 10);
        AppLogger.debug('==================================\n');
        
        // Print all fields that might contain phone numbers
        AppLogger.debug('\n=== PHONE NUMBER FIELDS IN RESPONSE ===');
        final allFields = _getAllKeys(data).toList()..sort();
        final phoneFields = allFields.where((field) => 
          field.toString().toLowerCase().contains('phone') ||
          field.toString().toLowerCase().contains('mobile') ||
          field.toString().toLowerCase().contains('contact')
        ).toList();
        
        if (phoneFields.isNotEmpty) {
          AppLogger.debug('Found ${phoneFields.length} potential phone number fields:');
          for (final field in phoneFields) {
            final value = _getNestedValue(data, field);
            AppLogger.debug('$field: $value (${value?.runtimeType})');
          }
        } else {
          AppLogger.debug('No phone number related fields found in response');
          AppLogger.debug('All available fields:');
          for (final field in allFields.take(50)) { // Limit to first 50 fields to avoid too much output
            AppLogger.debug('- $field');
          }
          if (allFields.length > 50) {
            AppLogger.debug('... and ${allFields.length - 50} more fields');
          }
        }
        AppLogger.debug('==================================\n');
        
        if (data['success'] == true) {
          // Try to get user data from different possible locations in the response
          final userData = data['user'] ?? data['data'] ?? data;
          if (userData == null) {
            AppLogger.error('Error: No user data found in response');
            AppLogger.error('Available keys in response: ${data.keys}');
            throw Exception('No user data found in response');
          }
          
          // Log all fields in the response for debugging
          if (userData is Map) {
            AppLogger.debug('\n=== USER DATA FIELDS ===');
            userData.forEach((key, value) {
              AppLogger.debug('$key: $value (${value?.runtimeType})');
            });
            AppLogger.debug('=========================\n');
            
            // Check for phone number in various possible fields and nested structures
            final possiblePhoneFields = [
              'phone', 'phone_number', 'mobile', 'contact_number',
              'user.phone', 'user.phone_number', 'user.mobile', 'user.contact_number',
              'profile.phone', 'profile.phone_number', 'profile.mobile', 'profile.contact_number'
            ];
            
            bool phoneFound = false;
            
            for (final field in possiblePhoneFields) {
              final value = _getNestedValue(userData, field);
              if (value != null) {
                AppLogger.debug('Found phone number in field "$field": $value');
                // Update the phone field directly in userData for easier access
                userData['phone'] = value.toString();
                phoneFound = true;
                break; // Stop at the first found phone number
              }
            }
            
            if (!phoneFound) {
              AppLogger.warning('WARNING: No phone number found in any expected fields');
              AppLogger.warning('All available fields: ${_getAllKeys(userData)}');
            }
          }
          
          return userData;
        } else {
          throw Exception(data['message'] ?? 'Failed to load profile');
        }
      } else {
        throw Exception('Failed to load profile: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.error('Error getting user profile', error: e);
      rethrow;
    }
  }
  
  // Get user portfolio
  Future<Map<String, dynamic>?> getPortfolio(String userId) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$userReviewsEndpoint$userId/portfolio'),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          return data['data'];
        } else if (response.statusCode == 404) {
          return null; // No portfolio exists yet
        } else {
          throw Exception(data['message'] ?? 'Failed to load portfolio');
        }
      } else if (response.statusCode == 404) {
        return null; // No portfolio exists yet
      } else {
        throw Exception('Failed to load portfolio: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.error('Error getting portfolio', error: e);
      rethrow;
    }
  }
  
  // Helper method to get a nested value from a map using dot notation
  dynamic _getNestedValue(Map<dynamic, dynamic> map, String key) {
    try {
      final keys = key.split('.');
      dynamic value = map;
      
      for (final k in keys) {
        if (value is Map && value.containsKey(k)) {
          value = value[k];
        } else {
          return null;
        }
      }
      
      return value;
    } catch (e) {
      AppLogger.debug('Error getting nested value for key $key: $e');
      return null;
    }
  }
  
  // Helper method to get all keys from a nested map
  Set<String> _getAllKeys(dynamic value, {String prefix = ''}) {
    final keys = <String>{};
    
    if (value is Map) {
      for (final key in value.keys) {
        final fullKey = prefix.isEmpty ? key : '$prefix.$key';
        keys.add(fullKey);
        
        if (value[key] is Map) {
          keys.addAll(_getAllKeys(value[key], prefix: fullKey));
        } else if (value[key] is List) {
          for (var i = 0; i < (value[key] as List).length; i++) {
            keys.addAll(_getAllKeys(value[key][i], prefix: '$fullKey[$i]'));
          }
        }
      }
    } else if (value is List) {
      for (var i = 0; i < value.length; i++) {
        keys.addAll(_getAllKeys(value[i], prefix: '$prefix[$i]'));
      }
    }
    
    return keys;
  }
  
  // Helper method to print JSON structure for debugging
  void _printJsonStructure(dynamic value, {String prefix = '', int maxDepth = 3, int currentDepth = 0}) {
    if (currentDepth > maxDepth) {
      AppLogger.debug('$prefix... (max depth reached)');
      return;
    }
    
    final indent = '  ' * currentDepth;
    
    if (value is Map) {
      if (value.isEmpty) {
        AppLogger.debug('$prefix{}');
        return;
      }
      
      AppLogger.debug('$prefix{');
      value.forEach((key, value) {
        if (value is Map || value is List) {
          AppLogger.debug('$indent  $key: ${value.runtimeType}');
          _printJsonStructure(value, prefix: '$indent  ', maxDepth: maxDepth, currentDepth: currentDepth + 1);
        } else {
          AppLogger.debug('$indent  $key: $value (${value?.runtimeType})');
        }
      });
      AppLogger.debug('$indent}');
    } else if (value is List) {
      if (value.isEmpty) {
        AppLogger.debug('${prefix}[]');
        return;
      }
      
      AppLogger.debug('${prefix}[');
      for (var i = 0; i < value.length; i++) {
        if (i > 2) { // Only show first 3 items
          AppLogger.debug('$indent  ... (${value.length - 3} more items)');
          break;
        }
        _printJsonStructure(value[i], prefix: '$indent  [$i] ', maxDepth: maxDepth, currentDepth: currentDepth + 1);
      }
      AppLogger.debug('$indent]');
    } else {
      AppLogger.debug('$prefix$value (${value?.runtimeType})');
    }
  }

  // Get user reviews
  Future<List<dynamic>> getUserReviews(String userId) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$userReviewsEndpoint$userId/reviews'),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['reviews'] is List) {
          return data['reviews'];
        } else {
          return [];
        }
      } else {
        throw Exception('Failed to load reviews: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.error('Error getting user reviews', error: e);
      return [];
    }
  }
  
  // Helper method to get headers
  Future<Map<String, String>> _getHeaders({bool includeAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    
    if (includeAuth) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('token')?.trim();
        
        if (token == null || token.isEmpty) {
          AppLogger.debug('No authentication token found in SharedPreferences');
          throw Exception('No authentication token available');
        }
        
        // Verify token format (basic validation)
        if (!token.contains('.')) {
          AppLogger.debug('Invalid token format: $token');
          throw Exception('Invalid token format');
        }
        
        // Note: We don't check token expiration here anymore
        // Token expiration is handled in _getAuthHeaders() with proper refresh logic
        // This prevents premature logouts when users are actively using the app
        
        // Get user ID from token
        final userId = JwtUtils.getUserId(token);
        
        // Add the token to headers
        headers['Authorization'] = 'Bearer $token';
        
        // Add user ID to headers if available
        if (userId != null) {
          // Safely convert userId to string without complex parsing
          final userIdStr = _safeToString(userId) ?? '';
          if (userIdStr.isEmpty) {
            AppLogger.debug('Warning: User ID is empty');
          } else {
            // Add headers with explicit string values
            headers['X-User-Id'] = userIdStr;
            headers['Subject'] = userIdStr;
            
            // Debug log the exact values and their types
            AppLogger.debug('Header values - X-User-Id: "${headers['X-User-Id']}" (${headers['X-User-Id']?.runtimeType ?? 'null'}), ' 
                'Subject: "${headers['Subject']}" (${headers['Subject']?.runtimeType ?? 'null'})');
          }
        } else {
          AppLogger.debug('Warning: Could not extract user ID from token');
        }
        
      } catch (e) {
        AppLogger.debug('Error in _getHeaders: $e');
        if (includeAuth) {
          // Only throw if auth was required
          rethrow;
        }
      }
    }
    
    AppLogger.debug('Request headers: $headers');
    return headers;
  }



  // Login user
  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final headers = await _getHeaders(includeAuth: false);
      // Ensure we're requesting JSON
      headers['Accept'] = 'application/json';
      
      AppLogger.debug('Login Request to: $baseUrl$loginEndpoint');
      AppLogger.debug('Request Headers: $headers');
      
      final response = await http.post(
        Uri.parse('$baseUrl$loginEndpoint'),
        headers: headers,
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      AppLogger.debug('Login Response Status: ${response.statusCode}');
      AppLogger.debug('Response Headers: ${response.headers}');
      AppLogger.debug('Response Body (first 500 chars): ${response.body.length > 500 ? response.body.substring(0, 500) + '...' : response.body}');

      // Check if response is HTML (starts with <!DOCTYPE)
      if (response.body.trim().startsWith('<!DOCTYPE') || 
          response.body.trim().startsWith('<html>') ||
          response.headers['content-type']?.contains('text/html') == true) {
        return {
          'success': false,
          'error': 'Received HTML response instead of JSON. The server might be experiencing issues or the endpoint is incorrect.',
          'response_sample': response.body.length > 100 ? response.body.substring(0, 100) + '...' : response.body,
        };
      }

      // Try to parse JSON
      dynamic responseData;
      try {
        responseData = jsonDecode(response.body);
      } catch (e) {
        return {
          'success': false,
          'error': 'Failed to parse server response as JSON',
          'response_sample': response.body.length > 100 ? response.body.substring(0, 100) + '...' : response.body,
        };
      }
      
      if (response.statusCode == 200) {
        if (responseData is Map && responseData['status'] == 'success') {
          final data = responseData['data'] ?? {};
          final tokens = data['tokens'] ?? {};
          final user = data['user'] ?? {};
          
          if (tokens is! Map || user is! Map) {
            return {
              'success': false,
              'error': 'Invalid response format from server',
              'response_data': responseData,
            };
          }
          
          // Save tokens and user data
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('token', tokens['access'] ?? tokens['access_token'] ?? '');
          await prefs.setString('refresh_token', tokens['refresh'] ?? tokens['refresh_token'] ?? '');
          await prefs.setString('user_id', user['id']?.toString() ?? '');
          await prefs.setString('user_email', user['email']?.toString() ?? '');
          await prefs.setString('user_full_name', user['full_name']?.toString() ?? '');
          await prefs.setString('user_type', user['user_type']?.toString() ?? '');
          
          return {
            'success': true, 
            'data': user,
            'tokens': tokens,
          };
        } else {
          return {
            'success': false, 
            'error': responseData['message'] ?? responseData['error'] ?? 'Login failed',
            'response_data': responseData,
          };
        }
      } else {
        return {
          'success': false, 
          'error': responseData is Map 
              ? (responseData['message'] ?? responseData['error'] ?? 'Login failed with status ${response.statusCode}')
              : 'Login failed with status ${response.statusCode}',
          'status_code': response.statusCode,
          'response_data': responseData,
        };
      }
    } catch (e) {
      AppLogger.debug('Login error: $e');
      return {
        'success': false, 
        'error': 'An error occurred during login: ${e.toString()}',
      };
    }
  }

  // Get profiles with pagination and filters
  // Fetches all profiles including those registered via the website
  Future<Map<String, dynamic>> getProfiles({
    int page = 1,
    int perPage = 20,
    String? userType,
    String? profession,
    String? search,
    double? minRating,
    bool? available,
    String sort = 'newest',
    String? subject,
    bool debug = false,
    bool requireAuth = false,
  }) async {
    if (debug) {
      AppLogger.debug('=== START getProfiles ===');
      AppLogger.debug('Page: $page, PerPage: $perPage, UserType: $userType, Search: $search');
      AppLogger.debug('Sort: $sort, Subject: $subject, RequireAuth: $requireAuth');
    }
    if (debug) {
      AppLogger.debug('=== START getProfiles ===');
      AppLogger.debug('Page: $page, PerPage: $perPage, UserType: $userType, Search: $search');
      AppLogger.debug('Sort: $sort, Subject: $subject, RequireAuth: $requireAuth');
    }
    try {
      // Build query parameters
      final queryParams = <String, String>{
        'page': page.toString(),
        'per_page': perPage.toString(),
        'sort': sort,
      };
      
      // Add subject if provided, otherwise don't include it
      if (subject != null && subject.isNotEmpty) {
        queryParams['subject'] = subject;
      } else {
        // If subject is not provided, don't include it in the request at all
        // This is to avoid the "Subject must be a string" error when an empty string is sent
      }

      // Add optional parameters if provided
      if (userType != null && userType.isNotEmpty) {
        queryParams['user_type'] = userType;
      }
      if (profession != null && profession.isNotEmpty) {
        queryParams['profession'] = profession;
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }
      if (minRating != null) {
        queryParams['min_rating'] = minRating.toString();
      }
      if (available != null) {
        queryParams['available'] = available.toString();
      }

      // Ensure we're getting all profiles by including all_registered=true parameter
      // This ensures we get users registered both via the app and website
      queryParams['all_registered'] = 'true';
      
      // Add a timestamp to prevent caching
      queryParams['_t'] = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Ensure per_page doesn't exceed the backend limit of 100
      if (perPage > 100) {
        perPage = 100;
      }
      queryParams['per_page'] = perPage.toString();
      
      final uri = Uri.parse('$baseUrl$profilesEndpoint').replace(
        queryParameters: queryParams,
      );
      
      if (debug) {
        AppLogger.debug('Fetching profiles with URI: $uri');
        AppLogger.debug('Query parameters: $queryParams');
      }

      if (debug) {
        // Only log the full request details in debug mode
        AppLogger.debug('=== DEBUG: Profile Request ===');
        AppLogger.debug('URL: $uri');
        // Skip printing headers in production as they may contain sensitive info
        if (kDebugMode) {
          AppLogger.debug('Query Params: $queryParams');
        }
        AppLogger.debug('=============================');
      }
      
      // Get headers with or without authentication based on requireAuth parameter
      final headers = await _getHeaders(includeAuth: requireAuth);
      if (debug) {
        AppLogger.debug('Sending request with headers: $headers');
      }
      
      // If authentication is required but no token is available, return early
      if (requireAuth && !headers.containsKey('Authorization')) {
        if (debug) {
          AppLogger.debug('Authentication required but no token available');
        }
        return {
          'success': false,
          'error': 'Authentication required',
          'requiresLogin': true,
        };
      }

      final response = await http.get(
        uri,
        headers: headers,
      ).timeout(const Duration(seconds: 15));

      if (debug) {
        AppLogger.debug('=== DEBUG: Profile Response ===');
        AppLogger.debug('Status: ${response.statusCode}');
        // Only log full response in debug mode
        if (kDebugMode) {
          final bodyPreview = response.body.length > 500 
              ? '${response.body.substring(0, 500)}... [truncated]' 
              : response.body;
          AppLogger.debug('Response body: $bodyPreview');
        }
        AppLogger.debug('==============================');
      }

      dynamic responseData;
      try {
        responseData = jsonDecode(response.body);
        // Log the complete response structure
        AppLogger.debug('=== RESPONSE STRUCTURE ===');
        AppLogger.debug('Response type: ${responseData.runtimeType}');
        if (responseData is Map) {
          AppLogger.debug('Response keys: ${responseData.keys}');
          if (responseData.containsKey('data')) {
            AppLogger.debug('Data type: ${responseData['data'].runtimeType}');
            if (responseData['data'] is List) {
              AppLogger.debug('Data length: ${responseData['data'].length}');
              if ((responseData['data'] as List).isNotEmpty) {
                AppLogger.debug('First item keys: ${(responseData['data'].first as Map).keys}');
              }
            }
          }
          if (responseData.containsKey('pagination')) {
            AppLogger.debug('Pagination: ${responseData['pagination']}');
          }
        }
        AppLogger.debug('=========================');
      } catch (e) {
        AppLogger.debug('Failed to parse response body: ${response.body}');
        AppLogger.debug('Error details: $e');
        rethrow;
      }
      
      if (response.statusCode == 200) {
        if (debug) {
          AppLogger.debug('Response status: ${response.statusCode}');
          AppLogger.debug('Response headers: ${response.headers}');
          AppLogger.debug('Response body (first 500 chars): ${response.body.length > 500 ? response.body.substring(0, 500) + '...' : response.body}');
        }

        // Handle successful response
        if (responseData['status'] == 'success') {
          List<dynamic> profiles = [];
          int total = 0;
          int currentPage = page;
          int totalPages = 1;
          
          // Debug the response structure
          if (debug) {
            AppLogger.debug('Response data keys: ${responseData.keys}');
          }
          
          // Handle the backend's response format
          if (responseData['data'] is List) {
            // Main format: data array with pagination object
            profiles = responseData['data'];
            
            // Get pagination info if available
            if (responseData['pagination'] is Map) {
              final pagination = responseData['pagination'] as Map;
              total = pagination['total_items'] ?? profiles.length;
              currentPage = pagination['page'] ?? page;
              totalPages = pagination['total_pages'] ?? 1;
              
              if (debug) {
                AppLogger.debug('Using backend pagination format');
                AppLogger.debug('Pagination data: $pagination');
              }
            } else {
              // Fallback if pagination is missing
              total = responseData['total'] ?? profiles.length;
              currentPage = page;
              totalPages = (total / perPage).ceil();
              
              if (debug) {
                AppLogger.debug('Using fallback pagination calculation');
              }
            }
            
            if (debug) {
              AppLogger.debug('Found ${profiles.length} profiles, Total: $total, Page: $currentPage/$totalPages');
              if (profiles.isNotEmpty) {
                AppLogger.debug('First profile keys: ${(profiles.first as Map).keys}');
              }
            }
          }
          
          AppLogger.debug('Successfully fetched ${profiles.length} profiles (page $currentPage of $totalPages)');
          
          return {
            'success': true,
            'profiles': profiles,
            'total': total,
            'page': currentPage,
            'perPage': perPage,
            'totalPages': totalPages,
          };
        } else {
          return {
            'success': false,
            'error': responseData['message'] ?? 'Failed to load profiles',
            'data': responseData,
          };
        }
      } else if (response.statusCode == 401) {
        // Handle unauthorized (token expired or invalid)
        if (debug) {
          AppLogger.debug('Authentication failed - token may be expired or invalid');
        }
        return {
          'success': false,
          'error': 'Your session has expired. Please log in again.',
          'requiresLogin': true,
          'statusCode': 401,
          'data': responseData,
        };
      } else if (response.statusCode == 403) {
        // Handle forbidden (no permission)
        return {
          'success': false,
          'error': 'You do not have permission to view these profiles',
          'requiresLogin': true,
          'statusCode': 403,
          'data': responseData,
        };
      } else {
        // Handle other error responses
        return {
          'success': false,
          'error': responseData['message'] ?? 
                  'Failed to load profiles (Status: ${response.statusCode})',
          'statusCode': response.statusCode,
          'data': responseData,
        };
      }
    } on SocketException {
      return {
        'success': false,
        'error': 'No internet connection. Please check your network and try again.',
      };
    } on HttpException {
      return {
        'success': false,
        'error': 'Could not connect to the server. Please try again later.',
      };
    } on TimeoutException {
      return {
        'success': false,
        'error': 'The connection timed out. Please try again.',
      };
    } catch (e, stackTrace) {
      if (debug) {
        AppLogger.debug('=== ERROR in getProfiles ===');
        AppLogger.debug('Error: $e');
        AppLogger.debug('Stack trace: $stackTrace');
        AppLogger.debug('===========================');
      }
      return {
        'success': false,
        'error': 'An error occurred while loading profiles: ${e.toString()}',
        'debug': debug ? e.toString() : null,
        'stackTrace': stackTrace.toString(),
      };
    } finally {
      if (debug) {
        print('=== END getProfiles ===');
      }
    }
  }

  // Forgot password
  // Sends a password reset email to the provided email address
  Future<Map<String, dynamic>> forgotPassword(String email) async {
    try {
      final url = Uri.parse('$baseUrl/api/v1/auth/forgot-password');
      final headers = {'Content-Type': 'application/json'};
      final body = jsonEncode({'email': email});
      
      AppLogger.debug('Sending forgot password request to: $url');
      AppLogger.debug('Request headers: $headers');
      AppLogger.debug('Request body: $body');
      
      final stopwatch = Stopwatch()..start();
      final response = await http.post(url, headers: headers, body: body);
      stopwatch.stop();
      
      AppLogger.debug('Response received in ${stopwatch.elapsedMilliseconds}ms');
      AppLogger.debug('Status code: ${response.statusCode}');
      AppLogger.debug('Response headers: ${response.headers}');
     AppLogger.debug('Response body: ${response.body}');
      
      if (response.statusCode >= 500) {
        AppLogger.debug('Server error (${response.statusCode}) during forgot password request');
        return {
          'success': false,
          'error': 'Server error occurred. Please try again later.',
          'statusCode': response.statusCode,
        };
      }
      
      try {
        final responseData = jsonDecode(response.body);
        return {
          'success': responseData['status'] == 'success',
          'message': responseData['message'] ?? 'Password reset email sent successfully',
          'statusCode': response.statusCode,
        };
      } catch (e) {
        AppLogger.debug('Error parsing response: $e');
        return {
          'success': false,
          'error': 'Invalid response format from server',
          'statusCode': response.statusCode,
        };
      }
    } catch (e, stackTrace) {
      AppLogger.debug('Error in forgotPassword: $e\n$stackTrace');
      return {
        'success': false, 
        'message': 'Error sending forgot password request: ${e.toString()}',
        'error': e,
      };
    }
  }

  // Chat messaging methods
  Future<List<Map<String, dynamic>>> getChatMessages(int otherUserId, {int page = 1, int limit = 50}) async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$chatMessagesEndpoint?other_user_id=$otherUserId&page=$page&limit=$limit'),
        headers: await _getAuthHeaders(),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return List<Map<String, dynamic>>.from(responseData['data'] ?? []);
      } else {
        throw Exception(responseData['message'] ?? 'Failed to load messages');
      }
    } catch (e) {
     AppLogger.debug('Error getting chat messages: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> sendMessage(int receiverId, String content) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$sendMessageEndpoint'),
        headers: await _getAuthHeaders(),
        body: jsonEncode({
          'receiver_id': receiverId,
          'content': content,
        }),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return responseData['data'] ?? {};
      } else {
        throw Exception(responseData['message'] ?? 'Failed to send message');
      }
    } catch (e) {
      AppLogger.debug('Error sending message: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getChatList() async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$chatListEndpoint'),
        headers: await _getAuthHeaders(),
      );
      
      final responseData = _handleResponse(response);
      if (responseData['status'] == 'success') {
        return List<Map<String, dynamic>>.from(responseData['data'] ?? []);
      } else {
        throw Exception(responseData['message'] ?? 'Failed to load chat list');
      }
    } catch (e) {
      AppLogger.debug('Error getting chat list: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> register(Map<String, dynamic> userData) async {
    try {
      final fullName = userData['full_name'];
      final email = userData['email'];
      final password = userData['password'];
      final phone = userData['phone'];
      final userType = userData['user_type'];
      
      if (fullName == null || email == null || password == null || phone == null || userType == null) {
        return {
          'success': false,
          'error': 'Missing required fields',
        };
      }
      print('Sending registration request to: $baseUrl$registerEndpoint');
      print('Request data: $userData');
      
      // Remove password from logged data for security
      final loggableData = Map<String, dynamic>.from(userData);
      if (loggableData.containsKey('password')) {
        loggableData['password'] = '***';
      }
      
      print('Sending registration data: $loggableData');
      
      final response = await http.post(
        Uri.parse('$baseUrl$registerEndpoint'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(userData),
      );

      print('Register Response Status: ${response.statusCode}');
      print('Register Response Body: ${response.body}');
      print('Register Response Body: ${response.body}');

      final responseData = jsonDecode(response.body);
      
      if (response.statusCode == 201) {
        if (responseData['status'] == 'success') {
          final data = responseData['data'];
          final tokens = data['tokens'];
          final user = data['user'];
          
          // Save tokens and user data
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', tokens['access_token']);
          await prefs.setString('refresh_token', tokens['refresh_token']);
          await prefs.setString('user_email', user['email']);
          await prefs.setString('user_full_name', user['full_name']);
          await prefs.setString('user_type', user['user_type']);
          
          return {
            'success': true,
            'data': user,
            'tokens': tokens,
          };
        } else {
          return {
            'success': false,
            'error': responseData['message'] ?? 'Registration failed',
          };
        }
      } else {
        return {
          'success': false,
          'error': responseData['message'] ?? 'Registration failed with status ${response.statusCode}',
        };
      }
    } catch (e) {
      return {'success': false, 'error': 'An error occurred: $e'};
    }
  }

  /// Deduct money from wallet for call charges using deduct-call endpoint
  Future<Map<String, dynamic>> deductCallCharge(double amount) async {
    try {
      final url = Uri.parse('$baseUrl$walletDeductCallEndpoint');
      final headers = await _getHeaders();
      final body = jsonEncode({'amount': amount});
      
      AppLogger.debug('Deducting call charge - URL: $url');
      AppLogger.debug('Headers: $headers');
      AppLogger.debug('Request body: $body');
      
      final response = await _client.post(url, headers: headers, body: body);
      AppLogger.debug('Response status: ${response.statusCode}');
      AppLogger.debug('Response body: ${response.body}');

      // First, try to parse the response as JSON
      dynamic responseData;
      try {
        responseData = jsonDecode(response.body);
        AppLogger.debug('Successfully parsed JSON response');
      } catch (e) {
        AppLogger.debug('Failed to parse JSON response: $e');
        return {
          'success': false,
          'message': 'Invalid response format from server',
          'raw': response.body,
        };
      }

      // Log the structure of the response for debugging
      AppLogger.debug('Response data type: ${responseData.runtimeType}');
      if (responseData is Map) {
        AppLogger.debug('Response keys: ${responseData.keys.join(', ')}');
      }

      // Handle different response formats
      if (responseData is! Map) {
        return {
          'success': false,
          'message': 'Invalid response format: expected JSON object',
          'raw': response.body,
        };
      }

      // Check for success in different possible formats
      final isSuccess = responseData['success'] == true || 
                       responseData['status'] == 'success';

      // Extract balance from different possible locations
      dynamic balance;
      if (responseData['data'] is Map && responseData['data']?['balance'] != null) {
        balance = responseData['data']?['balance'];
      } else if (responseData['balance'] != null) {
        balance = responseData['balance'];
      }

      // Extract message
      final message = responseData['message']?.toString() ?? 
                     responseData['msg']?.toString() ?? 
                     (isSuccess ? 'Call charge deducted successfully' : 'Failed to deduct call charge');

      AppLogger.debug('Operation status: $isSuccess');
      AppLogger.debug('Balance value: $balance (type: ${balance?.runtimeType})');
      
      return {
        'success': isSuccess,
        'message': message,
        'balance': balance,
        'data': responseData['data'] ?? responseData,
      };
    } catch (e, stackTrace) {
      AppLogger.error('Error in deductCallCharge', error: e, stackTrace: stackTrace);
      AppLogger.debug('Error type: ${e.runtimeType}');
      if (e is TypeError) {
        AppLogger.debug('TypeError details: ${e.toString()}');
      }
      return {
        'success': false,
        'message': 'Failed to deduct call charge. Error: ${e.toString()}',
      };
    }
  }

  // Handle call operations (initiate, update status)
  Future<Map<String, dynamic>> handleCall(Map<String, dynamic> callData) async {
    try {
      // Ensure caller_id and callee_id are integers
      final Map<String, dynamic> safeCallData = {
        'caller_id': callData['caller_id'] is int 
            ? callData['caller_id'] 
            : int.tryParse(callData['caller_id'].toString()) ?? 0,
        'callee_id': callData['callee_id'] is int 
            ? callData['callee_id'] 
            : int.tryParse(callData['callee_id'].toString()) ?? 0,
        'status': callData['status'] ?? 'initiated',
      };

      final response = await _client.post(
        Uri.parse('$baseUrl$callEndpoint'),
        headers: await _getHeaders(),
        body: jsonEncode(safeCallData),
      );

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        // Ensure the call data has consistent types
        final callData = data['call'] is Map ? Map<String, dynamic>.from(data['call']) : null;
        if (callData != null) {
          callData['caller_id'] = callData['caller_id'] is int 
              ? callData['caller_id'] 
              : int.tryParse(callData['caller_id']?.toString() ?? '0') ?? 0;
          callData['callee_id'] = callData['callee_id'] is int 
              ? callData['callee_id'] 
              : int.tryParse(callData['callee_id']?.toString() ?? '0') ?? 0;
        }
        
        return {
          'status': 'success',
          'call': callData,
          'message': data['message']?.toString(),
        };
      } else {
        return {
          'status': 'error',
          'message': data['message']?.toString() ?? 'Failed to handle call',
        };
      }
    } catch (e) {
      return {
        'status': 'error',
        'message': 'Error handling call: $e',
      };
    }
  }

  /// Update user profile information
  /// Uses PATCH to /api/v1/account endpoint for partial updates
  Future<Map<String, dynamic>> updateUserProfile(String userId, Map<String, dynamic> profileData) async {
    try {
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';
      
      // Process the profile data to ensure all values are JSON-serializable
      final processedData = _processProfileData(profileData);
      
      // Log the request for debugging
      AppLogger.debug('Updating user profile with data: $processedData');
      
      final response = await _client.patch(
        Uri.parse('$baseUrl$accountEndpoint'),
        headers: headers,
        body: jsonEncode(processedData),
      );
      
      // Log the response for debugging
      AppLogger.debug('Profile update response: ${response.statusCode} - ${response.body}');
      
      return _handleResponse(response);
    } catch (e) {
      AppLogger.debug('Error updating user profile: $e');
      rethrow;
    }
  }
  
  /// Helper method to process profile data before sending to API
  /// Converts numeric values to strings and ensures all values are JSON-serializable
  Map<String, dynamic> _processProfileData(Map<String, dynamic> data) {
    final Map<String, dynamic> result = {};
    
    data.forEach((key, value) {
      if (value == null) {
        result[key] = null;
      } else if (value is String) {
        result[key] = value;
      } else if (value is num) {
        // Convert all numeric values to string to avoid type mismatch
        result[key] = value.toString();
      } else if (value is bool) {
        result[key] = value;
      } else if (value is Map<String, dynamic>) {
        // Recursively process nested maps
        result[key] = _processProfileData(value);
      } else if (value is List) {
        // Process lists
        result[key] = value.map((item) {
          if (item is Map<String, dynamic>) {
            return _processProfileData(item);
          } else if (item is num) {
            return item.toString();
          }
          return item;
        }).toList();
      } else {
        // For any other type, convert to string as a fallback
        result[key] = value.toString();
      }
    });
    
    return result;
  }

  // Job Posting Methods
  
  /// Fetch job postings with pagination and filtering
  Future<Map<String, dynamic>> getJobPostings({
    int page = 1,
    int perPage = 10,
    String? category,
    double? minBudget,
    double? maxBudget,
    String? location,
    String? search,
    String? status,
    String sort = 'newest',
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final params = {
        'page': page.toString(),
        'per_page': perPage.toString(),
        if (category != null) 'category': category,
        if (minBudget != null) 'budget_min': minBudget.toString(),
        if (maxBudget != null) 'budget_max': maxBudget.toString(),
        if (location != null) 'location': location,
        if (search != null) 'search': search,
        if (status != null) 'status': status,
        'sort': sort,
      };

      final uri = Uri.parse('$baseUrl$jobsEndpoint').replace(
        queryParameters: params,
      );

      final response = await _client.get(
        uri,
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.error('Error fetching job postings: $e');
      rethrow;
    }
  }

  /// Create a new job posting with optional image uploads
  Future<Map<String, dynamic>> createJobPosting(
    Map<String, dynamic> jobData, {
    List<File>? images,
  }) async {
    try {
      // Log the request data for debugging
      AppLogger.debug('=== Creating Job Posting ===');
      AppLogger.debug('Endpoint: $baseUrl$jobsEndpoint');
      AppLogger.debug('Job Data: $jobData');
      AppLogger.debug('Images: ${images?.length ?? 0}');
      
      final headers = await _getAuthHeaders();
      
      // Always set the Content-Type based on whether we have images or not
      if (images == null || images.isEmpty) {
        // For JSON requests
        headers['Content-Type'] = 'application/json';
        AppLogger.debug('Sending JSON request with headers: $headers');
        AppLogger.debug('Request body: ${jsonEncode(jobData)}');
        
        final response = await _client.post(
          Uri.parse('$baseUrl$jobsEndpoint'),
          headers: headers,
          body: jsonEncode(jobData),
        );
        
        AppLogger.debug('Response status: ${response.statusCode}');
        AppLogger.debug('Response headers: ${response.headers}');
        AppLogger.debug('Response body: ${response.body}');
        
        return _handleResponse(response);
      }
      
      // For requests with images, use multipart/form-data
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl$jobsEndpoint'),
      );
      
      // Log the multipart request details
     AppLogger.debug('Creating multipart request with ${images.length} images');
      
      // Add headers - ensure we don't set Content-Type here as it will be set by the multipart request
      request.headers['Authorization'] = headers['Authorization']!;
      request.headers['Accept'] = 'application/json';
      
      // Add the job data as a JSON string in a form field
      request.fields['job'] = jsonEncode(jobData);
      AppLogger.debug('Added job data to form field: ${jsonEncode(jobData)}');
      
      AppLogger.debug('Request headers: ${request.headers}');
      
      // Add text fields - ensure proper JSON encoding for complex fields
      // We're now sending the entire job data as a single JSON string in the 'job' field
      // So we don't need to add each field individually
      
      // Log the job data being sent
      AppLogger.debug('Job data being sent: ${jsonEncode(jobData)}');
      
      // Add images
      for (var i = 0; i < images.length; i++) {
        try {
          final file = images[i];
          final fileName = file.path.split('/').last;
          
          AppLogger.debug('Adding image $i: $fileName (${file.lengthSync()} bytes)');
          
          final multipartFile = await http.MultipartFile.fromPath(
            'images', // This should match your backend's expected field name
            file.path,
            filename: fileName,
          );
          
          request.files.add(multipartFile);
          AppLogger.debug('Successfully added image $i to request');
        } catch (e) {
          AppLogger.debug('Error adding image $i: $e');
          rethrow;
        }
      }
      
      // Log the final request details before sending
      AppLogger.debug('Sending multipart request with ${request.files.length} files and ${request.fields.length} fields');
      
      try {
        // Send the request
        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);
        
        // Log the response details
        AppLogger.debug('Response status: ${response.statusCode}');
        AppLogger.debug('Response headers: ${response.headers}');
        AppLogger.debug('Response body: ${response.body}');
        
        return _handleResponse(response);
      } catch (e, stackTrace) {
       AppLogger.error('Error sending request', error: e, stackTrace: stackTrace);
        rethrow;
      }
    } on http.ClientException catch (e) {
      // Handle client-side errors (e.g., no internet connection)
      final errorMsg = 'Network error creating job posting: ${e.message}';
      AppLogger.debug(errorMsg);
      throw Exception(errorMsg);
    } on FormatException catch (e) {
      // Handle JSON parsing errors
      final errorMsg = 'Invalid response format: ${e.message}';
      AppLogger.debug(errorMsg);
      throw Exception(errorMsg);
    } catch (e, stackTrace) {
      // Log the full error and stack trace
      AppLogger.error('Error creating job posting', error: e, stackTrace: stackTrace);
      
      // If it's a response error, try to get more details
      if (e is http.Response) {
        final statusCode = e.statusCode;
        final responseBody = e.body;
        final errorMsg = 'API Error ($statusCode): $responseBody';
        AppLogger.debug(errorMsg);
        throw Exception(errorMsg);
      }
      
      // For other types of errors
      throw Exception('Failed to create job posting: ${e.toString()}');
    }
  }

  /// Get a specific job posting by ID
  Future<Map<String, dynamic>> getJobPosting(String jobId) async {
    try {
      final headers = await _getAuthHeaders();
      final response = await _client.get(
        Uri.parse('$baseUrl$jobsEndpoint/$jobId'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.debug('Error fetching job posting: $e');
      rethrow;
    }
  }

  /// Update a job posting
  Future<Map<String, dynamic>> updateJobPosting(
    String jobId,
    Map<String, dynamic> updates,
  ) async {
    try {
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';

      final response = await _client.put(
        Uri.parse('$baseUrl$jobsEndpoint/$jobId'),
        headers: headers,
        body: jsonEncode(updates),
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.debug('Error updating job posting: $e');
      rethrow;
    }
  }

  /// Delete a job posting
  Future<Map<String, dynamic>> deleteJobPosting(String jobId) async {
    try {
      final headers = await _getAuthHeaders();
      final response = await _client.delete(
        Uri.parse('$baseUrl$jobsEndpoint/$jobId'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.debug('Error deleting job posting: $e');
      rethrow;
    }
  }

  /// Apply for a job
  Future<Map<String, dynamic>> applyForJob(String jobId, {String? coverLetter}) async {
    try {
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';

      final body = {
        'job_id': jobId,
        if (coverLetter != null) 'cover_letter': coverLetter,
      };

      final response = await _client.post(
        Uri.parse('$baseUrl$jobsEndpoint/$jobId/apply'),
        headers: headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      AppLogger.debug('Error applying for job: $e');
      rethrow;
    }
  }

  /// Upload profile image
  Future<Map<String, dynamic>> uploadProfileImage(File imageFile) async {
    try {
      final headers = await _getAuthHeaders();
      
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/v1/profile/photo'),
      );
      
      request.headers.addAll(headers);
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          imageFile.path,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      AppLogger.debug('Error uploading profile image: $e');
      rethrow;
    }
  }
}
