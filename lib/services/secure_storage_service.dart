import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import '../utils/jwt_utils.dart';

/// Enhanced Secure Storage Service with comprehensive security features
class SecureStorageService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  // Storage Keys with versioning for migration support
  static const String _keyPrefix = 'fuetime_secure_v2_';
  static const String _keyToken = '${_keyPrefix}auth_token';
  static const String _keyRefreshToken = '${_keyPrefix}refresh_token';
  static const String _keyUserData = '${_keyPrefix}user_data';
  static const String _keyTokenExpiry = '${_keyPrefix}token_expiry';
  static const String _keyChecksum = '${_keyPrefix}checksum';
  static const String _keyVersion = '${_keyPrefix}version';
  static const String _keyBackup = '${_keyPrefix}backup';

  // Encryption configuration
  static const String _encryptionKey = 'fuetime_encryption_key_2024';
  static late final encrypt.Encrypter _encrypter;

  // Retry configuration
  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(milliseconds: 100);

  static bool _isInitialized = false;

  /// Initialize the secure storage service with encryption setup
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Initialize encryption
      final keyBytes = sha256.convert(utf8.encode(_encryptionKey)).bytes;
      final key = encrypt.Key(Uint8List.fromList(keyBytes.sublist(0, 32))); // AES-256 requires 32 bytes
      _encrypter = encrypt.Encrypter(encrypt.AES(key, mode: encrypt.AESMode.cbc));

      // Verify storage accessibility
      await _testStorageAccess();

      _isInitialized = true;
      debugPrint('SecureStorageService: Initialized successfully');
    } catch (e) {
      debugPrint('SecureStorageService: Initialization failed: $e');
      throw SecureStorageException('Failed to initialize secure storage: $e');
    }
  }

  /// Test storage accessibility with retry mechanism
  static Future<void> _testStorageAccess() async {
    await _retryOperation(() async {
      await _storage.write(key: _keyVersion, value: '2.0');
      final version = await _storage.read(key: _keyVersion);
      if (version != '2.0') {
        throw SecureStorageException('Storage test failed');
      }
      await _storage.delete(key: _keyVersion);
    });
  }

  /// Enhanced save auth data with validation and encryption
  static Future<void> saveAuthData(String token, String refreshToken, String userData) async {
    try {
      await _ensureInitialized();

      // Validate tokens before storing (with detailed logging)
      debugPrint('SecureStorageService: Validating token data...');
      if (!_isValidTokenData(token, refreshToken)) {
        debugPrint('SecureStorageService: Token validation failed - token length: ${token.length}, refresh token length: ${refreshToken.length}');
        throw SecureStorageException('Invalid token data provided');
      }
      debugPrint('SecureStorageService: Token validation passed');

      // Prepare data with metadata
      debugPrint('SecureStorageService: Encrypting auth data...');
      final encryptedToken = _encryptData(token);
      final encryptedRefreshToken = _encryptData(refreshToken);
      final encryptedUserData = _encryptData(userData);
      debugPrint('SecureStorageService: Auth data encrypted successfully');

      // Generate checksum for integrity verification (only on encrypted data, not metadata)
      final checksumData = {
        'token': encryptedToken,
        'refreshToken': encryptedRefreshToken,
        'userData': encryptedUserData,
      };
      final checksum = _generateChecksum(checksumData);
      
      // Prepare full data with metadata
      final authData = {
        'token': encryptedToken,
        'refreshToken': encryptedRefreshToken,
        'userData': encryptedUserData,
        'timestamp': DateTime.now().toIso8601String(),
        'version': '2.0',
        'checksum': checksum,
      };

      // Save atomically using transaction-like approach
      debugPrint('SecureStorageService: Saving auth data to secure storage...');
      await _retryOperation(() async {
        final futures = <Future<void>>[
          _storage.write(key: _keyToken, value: authData['token']),
          _storage.write(key: _keyRefreshToken, value: authData['refreshToken']),
          _storage.write(key: _keyUserData, value: authData['userData']),
          _storage.write(key: _keyChecksum, value: checksum),
          _storage.write(key: _keyVersion, value: authData['version']),
          if (_hasTokenExpiry(token))
            _storage.write(key: _keyTokenExpiry, value: _getTokenExpiry(token)),
        ];

        await Future.wait(futures);

        // Verify data integrity after save
        await _verifyDataIntegrity(authData);
      });

      debugPrint('SecureStorageService: Auth data saved and verified successfully');
    } catch (e, stackTrace) {
      debugPrint('SecureStorageService: Failed to save auth data: $e');
      debugPrint('SecureStorageService: Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Enhanced get auth data with validation and decryption
  static Future<Map<String, String?>> getAuthData() async {
    await _ensureInitialized();

    try {
      final futures = await _retryOperation(() async {
        final readFutures = <Future<String?>>[
          _storage.read(key: _keyToken),
          _storage.read(key: _keyRefreshToken),
          _storage.read(key: _keyUserData),
          _storage.read(key: _keyChecksum),
        ];
        return await Future.wait(readFutures);
      });

      final token = futures[0];
      final refreshToken = futures[1];
      final userData = futures[2];
      final checksum = futures[3];

      // Verify data integrity
      if (!_verifyIntegrity(token, refreshToken, userData, checksum)) {
        debugPrint('SecureStorageService: Data integrity check failed, clearing corrupted data');
        await clearAuthData();
        throw SecureStorageException('Data integrity check failed');
      }

      // Decrypt and validate tokens
      final decryptedToken = _decryptData(token);
      final decryptedRefreshToken = _decryptData(refreshToken);
      final decryptedUserData = _decryptData(userData);

      // Validate decrypted tokens
      if (!_validateDecryptedTokens(decryptedToken, decryptedRefreshToken)) {
        await clearAuthData();
        throw SecureStorageException('Token validation failed after decryption');
      }

      return {
        'token': decryptedToken,
        'refreshToken': decryptedRefreshToken,
        'userData': decryptedUserData,
      };
    } catch (e) {
      debugPrint('SecureStorageService: Error retrieving auth data: $e');
      if (e is SecureStorageException) rethrow;
      throw SecureStorageException('Failed to retrieve auth data: $e');
    }
  }

  /// Enhanced clear auth data with secure cleanup
  static Future<void> clearAuthData() async {
    await _ensureInitialized();

    try {
      await _retryOperation(() async {
        // Clear all auth-related keys
        final futures = <Future<void>>[
          _storage.delete(key: _keyToken),
          _storage.delete(key: _keyRefreshToken),
          _storage.delete(key: _keyUserData),
          _storage.delete(key: _keyTokenExpiry),
          _storage.delete(key: _keyChecksum),
          _storage.delete(key: _keyVersion),
          _storage.delete(key: _keyBackup),
        ];
        await Future.wait(futures);
      });

      // Clear sensitive data from memory
      _clearMemory();

      debugPrint('SecureStorageService: All auth data cleared successfully');
    } catch (e) {
      debugPrint('SecureStorageService: Error clearing auth data: $e');
      throw SecureStorageException('Failed to clear auth data: $e');
    }
  }

  /// Check if user is logged in with enhanced validation
  static Future<bool> isLoggedIn() async {
    try {
      final authData = await getAuthData();
      final token = authData['token'];

      if (token == null || token.isEmpty) {
        return false;
      }

      // Check if token is expired
      if (JwtUtils.isTokenExpired(token)) {
        debugPrint('SecureStorageService: Token is expired');
        await clearAuthData();
        return false;
      }

      return true;
    } catch (e) {
      debugPrint('SecureStorageService: Error checking login status: $e');
      return false;
    }
  }

  /// Get token expiration time
  static Future<DateTime?> getTokenExpiration() async {
    try {
      await _ensureInitialized();

      final expiryStr = await _retryOperation(() async {
        return await _storage.read(key: _keyTokenExpiry);
      });

      if (expiryStr != null) {
        return DateTime.parse(expiryStr);
      }

      // Fallback: try to get from token itself
      final authData = await getAuthData();
      final token = authData['token'];
      return JwtUtils.getTokenExpiration(token);
    } catch (e) {
      debugPrint('SecureStorageService: Error getting token expiration: $e');
      return null;
    }
  }

  /// Backup auth data for recovery
  static Future<String?> backupAuthData() async {
    try {
      await _ensureInitialized();

      final authData = await getAuthData();
      if (authData['token'] == null) {
        throw SecureStorageException('No auth data to backup');
      }

      final backupData = {
        'authData': authData,
        'timestamp': DateTime.now().toIso8601String(),
        'version': '2.0',
      };

      final backupJson = jsonEncode(backupData);
      final encryptedBackup = _encryptData(backupJson);

      await _retryOperation(() async {
        await _storage.write(key: _keyBackup, value: encryptedBackup);
      });

      debugPrint('SecureStorageService: Auth data backed up successfully');
      return encryptedBackup;
    } catch (e) {
      debugPrint('SecureStorageService: Backup failed: $e');
      throw SecureStorageException('Backup failed: $e');
    }
  }

  /// Restore auth data from backup
  static Future<bool> restoreAuthData(String encryptedBackup) async {
    try {
      await _ensureInitialized();

      final backupJson = _decryptData(encryptedBackup);
      final backupData = jsonDecode(backupJson);

      if (backupData['version'] != '2.0') {
        throw SecureStorageException('Incompatible backup version');
      }

      final authData = backupData['authData'];
      if (authData != null) {
        await saveAuthData(
          authData['token'] ?? '',
          authData['refreshToken'] ?? '',
          authData['userData'] ?? '{}',
        );
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('SecureStorageService: Restore failed: $e');
      throw SecureStorageException('Restore failed: $e');
    }
  }

  /// Migrate data from old storage format if needed
  static Future<void> migrateFromOldVersion() async {
    try {
      await _ensureInitialized();

      // Check if migration is needed
      final currentVersion = await _storage.read(key: _keyVersion);
      if (currentVersion == '2.0') {
        debugPrint('SecureStorageService: Already at latest version');
        return;
      }

      // Try to read old format data (for backward compatibility)
      final oldToken = await _storage.read(key: 'auth_token');
      final oldRefreshToken = await _storage.read(key: 'refresh_token');
      final oldUserData = await _storage.read(key: 'user_data');

      if (oldToken != null || oldRefreshToken != null || oldUserData != null) {
        debugPrint('SecureStorageService: Migrating from old format');

        // Save in new format
        await saveAuthData(
          oldToken ?? '',
          oldRefreshToken ?? '',
          oldUserData ?? '{}',
        );

        // Clear old data
        await _retryOperation(() async {
          final futures = <Future<void>>[
            _storage.delete(key: 'auth_token'),
            _storage.delete(key: 'refresh_token'),
            _storage.delete(key: 'user_data'),
          ];
          await Future.wait(futures);
        });

        debugPrint('SecureStorageService: Migration completed successfully');
      }
    } catch (e) {
      debugPrint('SecureStorageService: Migration failed: $e');
      // Don't throw here, migration failure shouldn't break the app
    }
  }

  // Private helper methods

  static Future<void> _ensureInitialized() async {
    if (!_isInitialized) {
      await initialize();
    }
  }

  static bool _isValidTokenData(String token, String refreshToken) {
    // At least one token must be provided
    if (token.isEmpty && refreshToken.isEmpty) {
      debugPrint('SecureStorageService: Both token and refresh token are empty');
      return false;
    }

    // Validate access token if provided
    if (token.isNotEmpty && !JwtUtils.isValidTokenFormat(token)) {
      debugPrint('SecureStorageService: Access token has invalid format');
      return false;
    }

    // Validate refresh token if provided (more lenient for refresh tokens)
    if (refreshToken.isNotEmpty && !JwtUtils.isValidTokenFormat(refreshToken)) {
      debugPrint('SecureStorageService: Refresh token has invalid format');
      // Don't fail if only refresh token is invalid, as long as access token is valid
      if (token.isEmpty) {
        return false;
      }
      debugPrint('SecureStorageService: Continuing with valid access token despite invalid refresh token');
    }

    return true;
  }

  static String _encryptData(String data) {
    if (data.isEmpty) return data;
    try {
      final iv = encrypt.IV.fromSecureRandom(16); // Generate unique IV for each encryption
      final encrypted = _encrypter.encrypt(data, iv: iv);
      // Store IV with encrypted data (IV + encrypted data)
      return '${iv.base64}:${encrypted.base64}';
    } catch (e) {
      debugPrint('SecureStorageService: Encryption failed: $e');
      throw SecureStorageException('Encryption failed');
    }
  }

  static String _decryptData(String? encryptedData) {
    if (encryptedData == null || encryptedData.isEmpty) {
      return '';
    }

    try {
      // Extract IV and encrypted data (format: "iv:encrypted")
      final parts = encryptedData.split(':');
      if (parts.length != 2) {
        throw SecureStorageException('Invalid encrypted data format');
      }

      final iv = encrypt.IV.fromBase64(parts[0]);
      final encrypted = encrypt.Encrypted.fromBase64(parts[1]);

      return _encrypter.decrypt(encrypted, iv: iv);
    } catch (e) {
      debugPrint('SecureStorageService: Decryption failed: $e');
      throw SecureStorageException('Decryption failed');
    }
  }

  static String _generateChecksum(Map<String, dynamic> data) {
    final jsonString = jsonEncode(data..remove('checksum'));
    return sha256.convert(utf8.encode(jsonString)).toString();
  }

  static bool _verifyIntegrity(String? token, String? refreshToken, String? userData, String? checksum) {
    if (token == null && refreshToken == null && userData == null) {
      return true; // No data is valid
    }

    if (checksum == null) {
      debugPrint('SecureStorageService: No checksum found for integrity verification');
      return false; // Checksum required for data integrity
    }

    // Create the same data structure used during save (without timestamp and version)
    // The checksum should only be based on the actual encrypted data
    final data = {
      'token': token,
      'refreshToken': refreshToken,
      'userData': userData,
    };

    final expectedChecksum = _generateChecksum(data);
    final isValid = checksum == expectedChecksum;
    
    if (!isValid) {
      debugPrint('SecureStorageService: Checksum mismatch - stored: $checksum, expected: $expectedChecksum');
    }
    
    return isValid;
  }

  static bool _validateDecryptedTokens(String? token, String? refreshToken) {
    if (token != null && token.isNotEmpty && !JwtUtils.isValidTokenFormat(token)) {
      return false;
    }

    if (refreshToken != null && refreshToken.isNotEmpty && !JwtUtils.isValidTokenFormat(refreshToken)) {
      return false;
    }

    return true;
  }

  static bool _hasTokenExpiry(String token) {
    try {
      return JwtUtils.getTokenExpiration(token) != null;
    } catch (e) {
      return false;
    }
  }

  static String _getTokenExpiry(String token) {
    final expiry = JwtUtils.getTokenExpiration(token);
    return expiry?.toIso8601String() ?? '';
  }

  static Future<void> _verifyDataIntegrity(Map<String, dynamic> authData) async {
    // Verify checksum after save
    final storedChecksum = await _storage.read(key: _keyChecksum);
    final expectedChecksum = authData['checksum'];

    if (storedChecksum != expectedChecksum) {
      throw SecureStorageException('Data integrity verification failed after save');
    }
  }

  static Future<T> _retryOperation<T>(Future<T> Function() operation) async {
    int attempts = 0;
    while (attempts < _maxRetries) {
      try {
        return await operation();
      } catch (e) {
        attempts++;
        if (attempts >= _maxRetries) {
          debugPrint('SecureStorageService: Operation failed after $attempts attempts: $e');
          throw SecureStorageException('Operation failed after $_maxRetries attempts: $e');
        }

        // Wait longer on mobile devices for better reliability
        final delay = _retryDelay * attempts * (Platform.isAndroid || Platform.isIOS ? 2 : 1);
        await Future.delayed(delay);
      }
    }

    throw SecureStorageException('Retry operation failed');
  }

  static void _clearMemory() {
    // Clear any cached sensitive data
    // Note: In Dart, we can't explicitly clear memory, but this serves as documentation
    // that sensitive data should not be cached unnecessarily
  }
}

/// Custom exception for secure storage operations
class SecureStorageException implements Exception {
  final String message;
  SecureStorageException(this.message);

  @override
  String toString() => 'SecureStorageException: $message';
}
