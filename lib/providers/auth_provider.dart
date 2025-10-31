import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/services/secure_storage_service.dart';
import '../utils/jwt_utils.dart';

class AuthProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  bool _isLoading = true; // Start with loading true by default
  String? _errorMessage;
  bool _isAuthenticated = false;
  Map<String, dynamic>? _userInfo;
  
  /// Initialize the auth state when the app starts - optimized for fast startup and reliable token persistence
  Future<void> initialize() async {
    print('AuthProvider: Starting robust initialization with secure token persistence');
    int retryCount = 0;
    const maxRetries = 3;
    
    // Declare variables at the method level to maintain scope
    String? token;
    String? refreshToken;
    SharedPreferences? prefs;
    
    while (retryCount < maxRetries) {
      try {
        _isLoading = true;
        _isAuthenticated = false;
        _errorMessage = null;
        notifyListeners();
        
        // Try to get tokens from secure storage first
        try {
          final authData = await SecureStorageService.getAuthData();
          token = authData['token'];
          refreshToken = authData['refreshToken'];
          final userData = authData['userData'];
          
          print('AuthProvider: Secure storage - access: ${token != null ? 'exists' : 'null'}, refresh: ${refreshToken != null ? 'exists' : 'null'}');
          
          // If we have valid tokens, use them
          if (token != null && refreshToken != null) {
            _isAuthenticated = true;
            if (userData != null) {
              _userInfo = Map<String, dynamic>.from(json.decode(userData));
            }
            _isLoading = false;
            notifyListeners();
            return;
          }
        } catch (e) {
          print('AuthProvider: Error reading from secure storage: $e');
          // Fall back to SharedPreferences if secure storage fails
        }
        
        // Fallback to SharedPreferences for backward compatibility
        try {
          prefs = await SharedPreferences.getInstance()
              .timeout(const Duration(seconds: 5), onTimeout: () {
            throw Exception('SharedPreferences initialization timeout');
          });
          
          token ??= prefs.getString('token');
          refreshToken ??= prefs.getString('refresh_token');
          final String? userData = prefs.getString('user_data');
          
          print('AuthProvider: SharedPreferences fallback - access: ${token != null ? 'exists' : 'null'}, refresh: ${refreshToken != null ? 'exists' : 'null'}');
          
          // If we found tokens in SharedPreferences, migrate them to secure storage
          if (token != null && refreshToken != null) {
            await SecureStorageService.saveAuthData(
              token, 
              refreshToken,
              userData ?? json.encode({}),
            );
            
            // Clear from SharedPreferences after migration
            await Future.wait([
              prefs.remove('token'),
              prefs.remove('refresh_token'),
              prefs.remove('user_data'),
            ]);
            
            _isAuthenticated = true;
            if (userData != null) {
              _userInfo = Map<String, dynamic>.from(json.decode(userData));
            }
            _isLoading = false;
            notifyListeners();
            return;
          }
        } catch (e) {
          print('AuthProvider: Error reading from SharedPreferences: $e');
          // Continue to token validation even if SharedPreferences access fails
        }
        
        // If we have a token, try to validate it
        if (token != null && token.isNotEmpty) {
          try {
            print('AuthProvider: Validating token...');
            
            // Check token format first
            if (!JwtUtils.isValidTokenFormat(token)) {
              print('AuthProvider: Invalid token format, clearing auth data');
              await _clearAuthDataSafely();
              break;
            }
            
            // Check if token is expired
            final isExpired = JwtUtils.isTokenExpired(token);
            print('AuthProvider: Token is ${isExpired ? 'expired' : 'valid'}');
            
            // If token is expired, try to refresh it first before clearing auth
            if (isExpired) {
              if (refreshToken != null && refreshToken.isNotEmpty) {
                print('AuthProvider: Access token expired, attempting refresh...');
                final refreshed = await _refreshTokenSilently();
                if (refreshed) {
                  print('AuthProvider: Token refresh successful, continuing with authentication');
                  _isAuthenticated = true;
                  await _loadCachedUserInfo();
                  _refreshUserInfoInBackground();
                  _isLoading = false;
                  notifyListeners();
                  return;
                } else {
                  print('AuthProvider: Token refresh failed, clearing auth data');
                  await _clearAuthDataSafely();
                }
              } else {
                print('AuthProvider: Token expired and no refresh token available');
                await _clearAuthDataSafely();
              }
            } else {
              // Token is valid, verify it's not malformed
              try {
                final userId = JwtUtils.getUserId(token);
                if (userId == null || userId.isEmpty) {
                  print('AuthProvider: Invalid token: No user ID found');
                } else {
                  print('AuthProvider: Token validation successful, user ID: $userId');
                  _isAuthenticated = true;
                  
                  // Store user ID for consistency
                  if (prefs != null) {
                    await prefs.setString('user_id', userId);
                  }

                  // Load cached user info for immediate UI update
                  await _loadCachedUserInfo();

                  // Refresh user data in background
                  _refreshUserInfoInBackground();

                  _isLoading = false;
                  notifyListeners();
                  return;
                }
              } catch (e) {
                print('AuthProvider: Token validation error: $e');
                await _clearAuthDataSafely();
              }
            }
          } catch (e) {
            print('AuthProvider: Error during token validation: $e');
            await _clearAuthDataSafely();
          }
        } else if (refreshToken != null && refreshToken.isNotEmpty) {
          // Try to get new token using refresh token
          print('AuthProvider: No access token but refresh token exists, attempting refresh...');
          final refreshed = await _refreshTokenSilently();
          if (refreshed) {
            _isAuthenticated = true;
            await _loadCachedUserInfo();
            _refreshUserInfoInBackground();
            _isLoading = false;
            notifyListeners();
            return;
          } else {
            print('AuthProvider: Refresh token refresh failed, clearing auth data');
            await _clearAuthDataSafely();
          }
        } else {
          print('AuthProvider: No valid tokens found, user not authenticated');
          await _clearAuthDataSafely();
        }
        
        // If we reach here, user is not authenticated
        break;
        
      } catch (e) {
        print('AuthProvider: Error during auth initialization (attempt ${retryCount + 1}): $e');
        retryCount++;
        
        if (retryCount >= maxRetries) {
          print('AuthProvider: Max retries reached, clearing auth data');
          try {
            await _clearAuthDataSafely();
          } catch (clearError) {
            print('AuthProvider: Error clearing auth data: $clearError');
          }
          break;
        } else {
          // Increased wait time for better reliability on mobile devices
          final delayMs = 200 * retryCount * (Platform.isAndroid || Platform.isIOS ? 2 : 1);
          print('AuthProvider: Waiting ${delayMs}ms before retry (attempt ${retryCount + 1})');
          await Future.delayed(Duration(milliseconds: delayMs));
        }
      }
    }
    
    _isLoading = false;
    notifyListeners();
    print('AuthProvider: Robust initialization completed');
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _isAuthenticated;
  Map<String, dynamic>? get userInfo => _userInfo;
  
  // Update user info in memory and SharedPreferences
  Future<void> setUserInfo(Map<String, dynamic> userInfo) async {
    _userInfo = Map<String, dynamic>.from(userInfo);
    
    // Save to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_info', jsonEncode(_userInfo));
    
    // Helper function to safely convert values to string
    String? _safeToString(dynamic value) {
      if (value == null) return null;
      return value.toString();
    }
    
    // Helper function to safely convert values to double
    double? _safeToDouble(dynamic value) {
      if (value == null) return null;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return double.tryParse(value.toString());
    }
    
    // Also update individual fields that might be used elsewhere
    final id = _safeToString(userInfo['id']);
    if (id != null) {
      await prefs.setString('user_id', id);
    }
    
    final username = _safeToString(userInfo['username']);
    if (username != null) {
      await prefs.setString('username', username);
    }
    
    final email = _safeToString(userInfo['email']);
    if (email != null) {
      await prefs.setString('email', email);
    }
    
    final fullName = _safeToString(userInfo['full_name']);
    if (fullName != null) {
      await prefs.setString('full_name', fullName);
    }
    
    final phone = _safeToString(userInfo['phone']);
    if (phone != null) {
      await prefs.setString('phone', phone);
    }
    
    final location = _safeToString(userInfo['location']);
    if (location != null) {
      await prefs.setString('location', location);
    }
    
    final hourlyRate = _safeToDouble(userInfo['hourly_rate']);
    if (hourlyRate != null) {
      await prefs.setDouble('hourly_rate', hourlyRate);
    }
    
    final paymentRate = _safeToDouble(userInfo['payment_rate']);
    if (paymentRate != null) {
      await prefs.setDouble('payment_rate', paymentRate);
    }
    
    final rateType = _safeToString(userInfo['rate_type']);
    if (rateType != null) {
      await prefs.setString('rate_type', rateType);
    }
    
    final paymentType = _safeToString(userInfo['payment_type']);
    if (paymentType != null) {
      await prefs.setString('payment_type', paymentType);
    }
    
    notifyListeners();
  }
  
  // For testing purposes only
  @visibleForTesting
  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  // Login with token from deep link
  Future<bool> loginWithToken(String token) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      if (JwtUtils.isTokenExpired(token)) {
        _errorMessage = 'The link has expired. Please try again.';
        await _clearAuthDataSafely();
        return false;
      }

      final prefs = await SharedPreferences.getInstance();
      
      // Save to both SecureStorage and SharedPreferences
      final userId = JwtUtils.getUserId(token);
      final userInfo = {
        'id': userId,
        'token': token,
      };
      
      await Future.wait([
        // Save to SecureStorage
        SecureStorageService.saveAuthData(token, '', jsonEncode(userInfo)),
        
        // Save to SharedPreferences for backward compatibility
        prefs.setString('token', token),
        if (userId != null) prefs.setString('user_id', userId),
      ]);

      _isAuthenticated = true;
      await getUserInfo(); // Fetch user info after setting token
      return true;
    } catch (e) {
      _errorMessage = 'An error occurred during login: ${e.toString()}';
      await _clearAuthDataSafely();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Enhanced login method with better token persistence
  Future<bool> login(String email, String password) async {
    print('AuthProvider: Starting enhanced login for $email');
    try {
      _isLoading = true;
      _errorMessage = null;
      _isAuthenticated = false;
      notifyListeners();

      final response = await _apiService.login(email, password);
      print('AuthProvider: Login response received');
      
      // Handle the response format from ApiService.login()
      if (response['success'] == true) {
        final data = response['data'];
        final tokens = response['tokens'];
        
        if (data != null && tokens != null && tokens['access_token'] != null) {
          final token = tokens['access_token'];
          final refreshToken = tokens['refresh_token'];
          
          print('AuthProvider: Access token obtained (${token.length} chars)');
          final prefs = await SharedPreferences.getInstance();
          
          // Prepare user data for storage
          final userInfo = {
            'id': data['id']?.toString(),
            'email': data['email']?.toString(),
            'full_name': data['full_name']?.toString(),
            'user_type': data['user_type']?.toString() ?? 'client',
            // Add any other user data you want to persist
          };
          
          // Store the tokens and user data atomically with enhanced error handling
          try {
            // Save to both SharedPreferences and SecureStorage
            final userInfoJson = jsonEncode(userInfo);
            
            // Save to SecureStorage
            await SecureStorageService.saveAuthData(
              token,
              refreshToken ?? '',
              userInfoJson,
            );
            
            // Also save to SharedPreferences for backward compatibility
            await Future.wait([
              prefs.setString('token', token),
              if (refreshToken != null) prefs.setString('refresh_token', refreshToken),
              prefs.setString('user_id', userInfo['id'] ?? ''),
              prefs.setString('user_email', userInfo['email'] ?? ''),
              prefs.setString('user_full_name', userInfo['full_name'] ?? ''),
              prefs.setString('user_type', userInfo['user_type'] ?? 'client'),
              prefs.setString('user_info', userInfoJson),
            ]);
            
            // Verify all critical data was stored correctly in SecureStorage
            final secureAuthData = await SecureStorageService.getAuthData();
            if (secureAuthData['token'] != token) {
              throw Exception('Failed to store authentication token in secure storage');
            }
            
            // Verify data in SharedPreferences
            final storedToken = prefs.getString('token');
            final storedRefreshToken = prefs.getString('refresh_token');
            final storedUserInfo = prefs.getString('user_info');
            final storedUserId = prefs.getString('user_id');
            
            if (storedToken == null || storedToken.isEmpty) {
              throw Exception('Failed to store authentication token in SharedPreferences');
            }
            
            if (storedRefreshToken == null || storedRefreshToken.isEmpty) {
              print('AuthProvider: Warning - Refresh token not stored in SharedPreferences, but continuing');
            }
            
            if (storedUserInfo == null || storedUserInfo.isEmpty) {
              throw Exception('Failed to store user info in SharedPreferences');
            }
            
            if (storedUserId == null || storedUserId.isEmpty) {
              throw Exception('Failed to store user ID in SharedPreferences');
            }
            
            // Update auth state
            _isAuthenticated = true;
            _userInfo = userInfo;
            _errorMessage = null;
            
            print('AuthProvider: Login successful, all data stored securely');
            return true;
          } catch (storageError) {
            print('AuthProvider: Error storing authentication data: $storageError');
            await _clearAuthDataSafely();
            throw Exception('Failed to save authentication data locally');
          }
        } else {
          _errorMessage = 'Invalid response format from server';
          print('Invalid response format: $response');
        }
      } else {
        _errorMessage = response['error']?.toString() ?? 'Login failed';
        print('Login failed: $_errorMessage');
      }
      
      // If we get here, login was not successful
      await _clearAuthDataSafely();
      _isAuthenticated = false;
      return false;
    } catch (e, stackTrace) {
      print('Login error: $e');
      print('Stack trace: $stackTrace');
      await _clearAuthDataSafely();
      _errorMessage = 'Login failed: ${e.toString()}';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Register user
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String userType,
    required String dateOfBirth,
    String? profession,
    String? experience,
    String? education,
    required String location,
    String? skills,
    String? paymentType,
    String? paymentCharge,
    File? profileImage,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Prepare skills as an array if provided
      List<String>? skillsList;
      if (skills != null && skills.isNotEmpty) {
        // Split skills by comma and trim whitespace
        skillsList = skills.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      }

      // Prepare registration data without profile image first
      final registrationData = {
        'full_name': fullName,
        'email': email,
        'password': password,
        'phone': phone,
        'user_type': userType,
        'date_of_birth': dateOfBirth,
        'location': location,
        if (profession != null && profession.isNotEmpty) 'profession': profession,
        if (experience != null && experience.isNotEmpty) 'experience': experience,
        if (education != null && education.isNotEmpty) 'education': education,
        if (skillsList != null && skillsList.isNotEmpty) 'skills': skillsList, // Send as array
        if (paymentType != null && paymentType.isNotEmpty) 'payment_type': paymentType,
        if (paymentCharge != null && paymentCharge.isNotEmpty) 'payment_charge': paymentCharge,
      };
      
      debugPrint('Registration data: $registrationData');

      // Register the user first
      final response = await _apiService.register(registrationData);
      _isLoading = false;

      debugPrint('Register response: $response');

      if (response['success'] == true) {
        // Handle successful registration
        final data = response['data'] ?? {};
        final tokens = response['tokens'] ?? response['data']?['tokens'];
        
        if (tokens != null) {
          // Store the token and user data
          final prefs = await SharedPreferences.getInstance();
          final token = tokens['access_token'] ?? tokens['access'];
          
          if (token == null) {
            _errorMessage = 'Authentication token not found in response';
            notifyListeners();
            return false;
          }
          
          // Store tokens and basic user info
          await prefs.setString('token', token);
          
          if (tokens['refresh_token'] != null || tokens['refresh'] != null) {
            await prefs.setString('refresh_token', tokens['refresh_token'] ?? tokens['refresh']);
          }
          
          // Extract all user data from the response
          final userData = {
            'id': data['id']?.toString(),
            'email': data['email']?.toString(),
            'full_name': data['full_name']?.toString(),
            'user_type': data['user_type']?.toString() ?? 'client',
            'profile_photo': data['profile_photo'] ?? data['profile_image'] ?? data['photo_url'],
            'location': data['location']?.toString(),
            'profession': data['profession']?.toString(),
            'experience': data['experience']?.toString(),
            'education': data['education']?.toString(),
            'skills': data['skills'] is List ? data['skills'] : (data['skills'] is String ? [data['skills']] : []),
            'payment_type': data['payment_type']?.toString(),
            'payment_charge': data['payment_charge']?.toString(),
          };
          
          // Store all user data in shared preferences
          final prefsUpdates = <Future>[
            if (userData['id'] != null) prefs.setString('user_id', userData['id']!),
            if (userData['email'] != null) prefs.setString('user_email', userData['email']!),
            if (userData['full_name'] != null) prefs.setString('user_full_name', userData['full_name']!),
            prefs.setString('user_type', userData['user_type']!),
            if (userData['profile_photo'] != null) prefs.setString('profile_photo', userData['profile_photo']!),
            if (userData['location'] != null) prefs.setString('user_location', userData['location']!),
            if (userData['profession'] != null) prefs.setString('user_profession', userData['profession']!),
            if (userData['experience'] != null) prefs.setString('user_experience', userData['experience']!),
            if (userData['education'] != null) prefs.setString('user_education', userData['education']!),
            if (userData['skills'] is List) prefs.setStringList('user_skills', 
                (userData['skills'] as List).map((s) => s.toString()).toList()),
            if (userData['payment_type'] != null) prefs.setString('payment_type', userData['payment_type']!),
            if (userData['payment_charge'] != null) prefs.setString('payment_charge', userData['payment_charge']!),
          ];
          
          await Future.wait(prefsUpdates);
          
          debugPrint('User data saved to shared preferences');
          
          // Update auth state
          _isAuthenticated = true;
          _errorMessage = null;
          _userInfo = Map<String, dynamic>.from(data);
          notifyListeners();
          
          // If there's a profile image, upload it after successful registration
          if (profileImage != null) {
            try {
              debugPrint('Uploading profile image after registration...');
              final imageUrl = await uploadProfileImage(profileImage);
              debugPrint('Profile image uploaded successfully: $imageUrl');
              
              // Update the profile photo in shared preferences
              if (imageUrl.isNotEmpty) {
                await prefs.setString('profile_photo', imageUrl);
                if (_userInfo != null) {
                  _userInfo!['profile_photo'] = imageUrl;
                  _userInfo!['profile_image'] = imageUrl; // For backward compatibility
                }
                notifyListeners();
              }
            } catch (e) {
              debugPrint('Failed to upload profile image after registration: $e');
              // Don't fail registration if image upload fails
            }
          }
          
          return true;
        } else {
          // If we have no tokens but registration was successful, try to login
          debugPrint('No tokens in response, attempting to login...');
          return await login(email, password);
        }
      } else {
        _errorMessage = response['error']?.toString() ?? 
                       response['message']?.toString() ?? 
                       'Registration failed. Please check your details and try again.';
        notifyListeners();
        return false;
      }
    } catch (e, stackTrace) {
      _isLoading = false;
      _errorMessage = 'An error occurred during registration: ${e.toString()}';
      print('Registration error: $e\n$stackTrace');
      notifyListeners();
      return false;
    }
  }

  // Load cached user info from SharedPreferences
  Future<void> _loadCachedUserInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedUserInfo = prefs.getString('user_info');
      
      if (cachedUserInfo != null && cachedUserInfo.isNotEmpty) {
        _userInfo = Map<String, dynamic>.from(jsonDecode(cachedUserInfo));
        print('Loaded cached user info: ${_userInfo?['full_name']}');
      } else {
        // Fallback: construct user info from individual cached fields
        final userId = prefs.getString('user_id');
        final userEmail = prefs.getString('user_email');
        final userFullName = prefs.getString('user_full_name');
        final userType = prefs.getString('user_type');
        
        if (userId != null || userEmail != null || userFullName != null) {
          _userInfo = {
            if (userId != null) 'id': userId,
            if (userEmail != null) 'email': userEmail,
            if (userFullName != null) 'full_name': userFullName,
            if (userType != null) 'user_type': userType,
          };
          print('Constructed user info from cached fields');
        }
      }
    } catch (e) {
      print('Error loading cached user info: $e');
    }
  }

  // Silently refresh token using refresh token with enhanced error handling
  Future<bool> _refreshTokenSilently() async {
    print('AuthProvider: Starting enhanced silent token refresh');
  
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Get refresh token with enhanced type safety and error handling
      String? refreshToken;
      
      try {
        refreshToken = prefs.getString('refresh_token');
        if (refreshToken == null) {
          // Fallback: try getting as dynamic and convert to string
          final dynamicRefreshToken = prefs.get('refresh_token');
          refreshToken = dynamicRefreshToken?.toString();
          if (refreshToken != null && refreshToken.isNotEmpty) {
            // Save it back as a proper string
            await prefs.setString('refresh_token', refreshToken);
          }
        }
      } catch (e) {
        print('AuthProvider: Error reading refresh token: $e');
        await _clearAuthDataSafely();
        return false;
      }
      
      if (refreshToken == null || refreshToken.isEmpty) {
        print('AuthProvider: No refresh token available for silent refresh');
        await _clearAuthDataSafely();
        return false;
      }
      
      // Validate refresh token format
      if (!JwtUtils.isValidTokenFormat(refreshToken)) {
        print('AuthProvider: Invalid refresh token format');
        await _clearAuthDataSafely();
        return false;
      }
      
      // Check if refresh token is expired
      if (JwtUtils.isTokenExpired(refreshToken)) {
        print('AuthProvider: Refresh token is expired');
        await _clearAuthDataSafely();
        return false;
      }
      
      print('AuthProvider: Attempting to refresh access token using refresh token');
      
      try {
        final response = await ApiService().refreshToken(refreshToken)
            .timeout(const Duration(seconds: 15)); // Increased timeout
        
        if (response == null || response['success'] != true) {
          final errorMsg = response?['message'] ?? 'Invalid response from server';
          print('AuthProvider: Token refresh failed: $errorMsg');
          await _clearAuthDataSafely();
          return false;
        }
        
        final tokens = response['tokens'];
        final newToken = tokens?['access_token']?.toString();
        final newRefreshToken = tokens?['refresh_token']?.toString();
        
        if (newToken == null || newToken.isEmpty) {
          print('AuthProvider: Received empty access token');
          await _clearAuthDataSafely();
          return false;
        }
        
        // Validate new token format
        if (!JwtUtils.isValidTokenFormat(newToken)) {
          print('AuthProvider: Received invalid access token format');
          await _clearAuthDataSafely();
          return false;
        }
        
        // Store tokens atomically with enhanced error handling
        try {
          await Future.wait([
            prefs.setString('token', newToken),
            if (newRefreshToken != null && newRefreshToken.isNotEmpty) 
              prefs.setString('refresh_token', newRefreshToken),
          ]);
          
          print('AuthProvider: Token refreshed successfully');
          return true;
        } catch (storageError) {
          print('AuthProvider: Error storing new tokens: $storageError');
          // Clear potentially corrupted tokens
          await _clearAuthDataSafely();
          return false;
        }
      } catch (e) {
        print('AuthProvider: Error during token refresh API call: $e');
        // On any error, clear auth data to prevent getting stuck in a bad state
        await _clearAuthDataSafely();
        return false;
      }
    } catch (e) {
      print('AuthProvider: Unexpected error in _refreshTokenSilently: $e');
      await _clearAuthDataSafely();
      return false;
    }  
  }

  // Background refresh of user info
  Future<void> _refreshUserInfoInBackground() async {
    try {
      print('Starting background user info refresh');
      await getUserInfo();
      print('Background user info refresh completed');
    } catch (e) {
      print('Background user info refresh failed: $e');
      // Don't update UI or change auth state on background refresh failure
    }
  }

  // Clear all auth data with enhanced error handling
  Future<void> _clearAuthDataSafely() async {
    print('AuthProvider: Clearing all authentication data safely');
    
    // Clear from both SharedPreferences and SecureStorage
    try {
      // Clear from SecureStorage
      try {
        await SecureStorageService.clearAuthData();
        print('AuthProvider: Successfully cleared secure storage');
      } catch (e) {
        print('AuthProvider: Error clearing secure storage: $e');
      }
      
      // Clear from SharedPreferences
      try {
        final prefs = await SharedPreferences.getInstance();
        
        // Get all keys before clearing for debugging
        final keysBefore = prefs.getKeys();
        print('AuthProvider: Keys before clear: $keysBefore');
        
        // Clear all authentication-related data with individual error handling
        final authKeys = [
          'token',
          'refresh_token',
          'user_id',
          'user_email',
          'user_full_name',
          'user_type',
          'user_info',
          'profile_photo',
          'user_location',
          'user_profession',
          'user_experience',
          'user_education',
          'user_skills',
          'payment_type',
          'payment_charge',
        ];
        
        int clearedCount = 0;
        for (final key in authKeys) {
          try {
            final removed = await prefs.remove(key);
            if (removed) clearedCount++;
          } catch (e) {
            print('AuthProvider: Error removing key $key: $e');
          }
        }
        
        // Verify keys were removed
        final keysAfter = prefs.getKeys();
        final remainingAuthKeys = keysAfter.where((key) => authKeys.contains(key)).length;
        print('AuthProvider: Successfully cleared $clearedCount authentication keys, $remainingAuthKeys remaining');
      } catch (e) {
        print('AuthProvider: Error clearing SharedPreferences: $e');
      }
      
      _isAuthenticated = false;
      _userInfo = null;
      _isLoading = false;
      _errorMessage = null;
      
      print('AuthProvider: Auth state reset to unauthenticated');
    } catch (e) {
      print('AuthProvider: Error during safe auth data clearing: $e');
      // Force reset even if clearing fails
      _isAuthenticated = false;
      _userInfo = null;
      _isLoading = false;
      _errorMessage = null;
    }
  }

  // Clear any error messages
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Logout user
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      // Clear all authentication data
      await _clearAuthDataSafely();
      
      // Reset all state variables
      _isAuthenticated = false;
      _userInfo = null;
      _errorMessage = null;
      _isLoading = false;
      
      print('User logged out successfully');
    } catch (e) {
      print('Error during logout: $e');
      // Still mark as logged out even if there was an error
      _isAuthenticated = false;
      _userInfo = null;
      _isLoading = false;
    }
    
    notifyListeners();
  }

  // Check if user is logged in
  Future<bool> checkAuthStatus() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      
      if (token == null || token.isEmpty) {
        _isAuthenticated = false;
        await _clearAuthDataSafely();
        return false;
      }
      
      // Verify token is not expired - if expired, try to refresh
      if (JwtUtils.isTokenExpired(token)) {
        print('Token expired during auth check, attempting refresh...');
        
        // Try to refresh the token
        final refreshToken = prefs.getString('refresh_token');
        if (refreshToken != null && refreshToken.isNotEmpty) {
          final refreshed = await _refreshTokenSilently();
          if (refreshed) {
            _isAuthenticated = true;
            return true;
          }
        }
        
        // If refresh failed, clear auth data
        _isAuthenticated = false;
        await _clearAuthDataSafely();
        return false;
      }
      
      // Token is valid, update user info
      _isAuthenticated = true;
      
      // Update user ID from token if needed
      final userId = JwtUtils.getUserId(token);
      if (userId != null) {
        await prefs.setString('user_id', userId);
      }
      
      return true;
    } catch (e) {
      print('Error checking auth status: $e');
      _isAuthenticated = false;
      await _clearAuthDataSafely();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  // Get user info
  Future<Map<String, dynamic>> getUserInfo() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      
      if (token == null || token.isEmpty) {
        _isLoading = false;
        _isAuthenticated = false;
        notifyListeners();
        return {}; // Return empty map if not authenticated
      }
      
      // Get fresh user data from the server
      final userData = await ApiService().getAccountInfo();
      
      if (userData.isNotEmpty) {
        // Prepare all user data for storage
        final userInfo = {
          'id': userData['id']?.toString(),
          'email': userData['email']?.toString() ?? '',
          'full_name': userData['full_name']?.toString() ?? '',
          'user_type': userData['user_type']?.toString() ?? 'client',
          'profile_photo': userData['profile_photo'] ?? userData['profile_image'] ?? userData['photo_url'],
          'location': userData['location']?.toString(),
          'profession': userData['profession']?.toString(),
          'experience': userData['experience']?.toString(),
          'education': userData['education']?.toString(),
          'skills': userData['skills'] is List ? userData['skills'] : 
                   (userData['skills'] is String ? [userData['skills']] : []),
          'payment_type': userData['payment_type']?.toString(),
          'payment_charge': userData['payment_charge']?.toString(),
        };
        
        // Save all user data to shared preferences
        final prefsUpdates = <Future>[
          if (userInfo['id'] != null) prefs.setString('user_id', userInfo['id']!),
          prefs.setString('user_email', userInfo['email']!),
          prefs.setString('user_full_name', userInfo['full_name']!),
          prefs.setString('user_type', userInfo['user_type']!),
          if (userInfo['profile_photo'] != null) prefs.setString('profile_photo', userInfo['profile_photo']!),
          if (userInfo['location'] != null) prefs.setString('user_location', userInfo['location']!),
          if (userInfo['profession'] != null) prefs.setString('user_profession', userInfo['profession']!),
          if (userInfo['experience'] != null) prefs.setString('user_experience', userInfo['experience']!),
          if (userInfo['education'] != null) prefs.setString('user_education', userInfo['education']!),
          if (userInfo['skills'] is List) prefs.setStringList('user_skills', 
              (userInfo['skills'] as List).map((s) => s.toString()).toList()),
          if (userInfo['payment_type'] != null) prefs.setString('payment_type', userInfo['payment_type']!),
          if (userInfo['payment_charge'] != null) prefs.setString('payment_charge', userInfo['payment_charge']!),
        ];
        
        await Future.wait(prefsUpdates);
        
        // Update the user info in the provider state
        _userInfo = Map<String, dynamic>.from(userInfo);
        _isAuthenticated = true;
        
        debugPrint('User info updated in AuthProvider');
      }
      
      _isLoading = false;
      notifyListeners();
      return userData;
    } catch (e) {
      _isLoading = false;
      _isAuthenticated = false;
      _errorMessage = e.toString();
      notifyListeners();
      
      // If it's a 401 error, clear the token and mark as unauthenticated
      if (e.toString().contains('401')) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('token');
        return {}; // Return empty map on auth failure
      }
      
      rethrow;
    }
  }
  
  // Update user profile
  Future<bool> updateProfile(Map<String, dynamic> updates) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    
    try {
      // Update the profile on the server
      await ApiService().updateAccountInfo(updates);
      
      // Update local storage with any changed fields
      final prefs = await SharedPreferences.getInstance();
      final prefsUpdates = <Future>[];
      
      // Update local _userInfo map with the new values
      if (_userInfo == null) {
        _userInfo = {};
      }
      
      // Update each field in the updates map
      updates.forEach((key, value) {
        _userInfo![key] = value;
        
        // Update shared preferences for important fields
        switch (key) {
          case 'email':
            prefsUpdates.add(prefs.setString('user_email', value));
            break;
          case 'full_name':
            prefsUpdates.add(prefs.setString('user_full_name', value));
            break;
          case 'location':
            prefsUpdates.add(prefs.setString('user_location', value));
            break;
          case 'profession':
            prefsUpdates.add(prefs.setString('user_profession', value));
            break;
          case 'experience':
            prefsUpdates.add(prefs.setString('user_experience', value));
            break;
          case 'education':
            prefsUpdates.add(prefs.setString('user_education', value));
            break;
          case 'skills':
            if (value is List) {
              prefsUpdates.add(prefs.setStringList('user_skills', value.map((s) => s.toString()).toList()));
            } else if (value is String) {
              prefsUpdates.add(prefs.setStringList('user_skills', [value]));
            }
            break;
          case 'payment_type':
            prefsUpdates.add(prefs.setString('payment_type', value.toString()));
            break;
          case 'payment_charge':
          case 'hourly_rate':
            prefsUpdates.add(prefs.setString('payment_charge', value.toString()));
            break;
        }
      });
      
      // Wait for all shared preferences updates to complete
      await Future.wait(prefsUpdates);
      
      _isLoading = false;
      notifyListeners();
      
      // Force a refresh of the user data to ensure consistency
      await getUserInfo();
      
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }
  
  // Change password
  Future<bool> changePassword(String currentPassword, String newPassword) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    
    try {
      final success = await ApiService().changePassword(currentPassword, newPassword);
      _isLoading = false;
      notifyListeners();
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }
  
  // Deactivate account
  Future<bool> deactivateAccount({String? password}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    
    try {
      final success = await ApiService().deactivateAccount(password: password);
      if (success) {
        // Logout if deactivation was successful
        await logout();
      }
      _isLoading = false;
      notifyListeners();
      return success;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }
  
  // Get notification preferences
  Future<Map<String, dynamic>> getNotificationPreferences() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    
    try {
      final prefs = await ApiService().getNotificationPreferences();
      _isLoading = false;
      notifyListeners();
      return prefs;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }
  
  // Update notification preferences
  Future<Map<String, dynamic>> updateNotificationPreferences(Map<String, dynamic> preferences) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    
    try {
      final updatedPrefs = await ApiService().updateNotificationPreferences(preferences);
      _isLoading = false;
      notifyListeners();
      return updatedPrefs;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }
  
  // Upload profile image
  Future<String> uploadProfileImage(File imageFile) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    
    try {
      // Get auth token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      
      if (token == null) {
        throw Exception('User not authenticated');
      }

      // Validate file size (max 5MB)
      final fileSize = await imageFile.length();
      if (fileSize > 5 * 1024 * 1024) { // 5MB
        throw Exception('Image size should be less than 5MB');
      }

      // Create the request
      final uri = Uri.parse('${ApiService.baseUrl}${ApiService.accountEndpoint}/profile-image');
      
      // Create the multipart request
      final request = http.MultipartRequest('POST', uri);
      
      // Add authorization and content type headers
      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        'Content-Type': 'multipart/form-data',
      });
      
      // Add file to the request
      final fileExtension = imageFile.path.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png'].contains(fileExtension)) {
        throw Exception('Invalid image format. Please use JPG or PNG.');
      }
      
      // Add file to the request
      final stream = http.ByteStream(imageFile.openRead());
      final length = await imageFile.length();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      
      // Create the multipart file with field name 'photo'
      final multipartFile = http.MultipartFile(
        'photo',
        stream,
        length,
        filename: 'profile_$timestamp.$fileExtension',
        contentType: MediaType('image', fileExtension == 'png' ? 'png' : 'jpeg'),
      );
      request.files.add(multipartFile);
      
      // Debug log the request
      debugPrint('=== Profile Image Upload Request ===');
      debugPrint('URL: $uri');
      debugPrint('Method: ${request.method}');
      debugPrint('Headers: ${request.headers}');
      debugPrint('File size: ${(length / 1024).toStringAsFixed(2)} KB');
      debugPrint('File extension: $fileExtension');
      debugPrint('Content-Type: ${multipartFile.contentType}');
      debugPrint('Filename: ${multipartFile.filename}');
      debugPrint('Field name: ${multipartFile.field}');
      debugPrint('Request files: ${request.files.map((f) => '${f.field}: ${f.filename}').join(', ')}');
      debugPrint('==============================');
      
      // Send the request
      debugPrint('Sending request...');
      final response = await request.send();
      final responseString = await response.stream.bytesToString();
      
      debugPrint('=== Profile Image Upload Response ===');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('Headers: ${response.headers}');
      debugPrint('Body: $responseString');
      debugPrint('==============================');
      
      final responseData = json.decode(responseString);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (responseData['status'] == 'success') {
          // Get the image URL from the response
          String? imageUrl = responseData['photo_url'] ?? responseData['image_url'];
          
          if (imageUrl == null) {
            throw Exception('No image URL returned from server');
          }
          
          // Ensure the URL is absolute (add base URL if it's a relative path)
          if (!imageUrl.startsWith('http')) {
            if (imageUrl.startsWith('/')) {
              imageUrl = '${ApiService.baseUrl}$imageUrl';
            } else {
              imageUrl = '${ApiService.baseUrl}/$imageUrl';
            }
          }
          
          // Update local storage
          await prefs.setString('profile_photo', imageUrl);
          
          // Update in-memory user info
          if (_userInfo != null) {
            _userInfo!['profile_photo'] = imageUrl;
            _userInfo!['photo_url'] = imageUrl; // For backward compatibility
            
            // Force a refresh of the user data
            await getUserInfo();
          }
          
          await prefs.setString('profile_photo', imageUrl);
          
          // Update user info in memory
          if (_userInfo != null) {
            _userInfo!['profile_photo'] = imageUrl;
          }
          
          _isLoading = false;
          notifyListeners();
          
          debugPrint('Successfully updated profile image to: $imageUrl');
          return imageUrl;
        } else {
          final errorMsg = responseData['message'] ?? 'Failed to upload profile image';
          debugPrint('Server error: $errorMsg');
          throw Exception(errorMsg);
        }
      } else {
        // Handle 422 validation errors
        if (response.statusCode == 422) {
          final errors = responseData['errors'] ?? responseData['message'];
          debugPrint('Validation errors: $errors');
          throw Exception(errors is Map ? 
            errors.entries.map((e) => '${e.key}: ${e.value}').join('\n') :
            'Invalid image. Please try another image.'
          );
        }
        final errorMsg = responseData['message'] ?? 
          'Failed to upload profile image. Status: ${response.statusCode}';
        debugPrint('Upload failed: $errorMsg');
        throw Exception(errorMsg);
      }
    } catch (e, stackTrace) {
      debugPrint('Error in uploadProfileImage: $e');
      debugPrint('Stack trace: $stackTrace');
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }
}
