import 'dart:convert';
import 'dart:convert' show utf8, base64Url;

import 'package:jwt_decoder/jwt_decoder.dart';

class JwtUtils {
  // Decode JWT token to get user info
  static Map<String, dynamic>? decodeToken(String? token) {
    if (token == null || token.isEmpty) {
      print('JwtUtils: No token provided');
      return null;
    }
    
    try {
      print('JwtUtils: Decoding token (${token.length} chars)');
      
      // Basic token validation
      final parts = token.split('.');
      if (parts.length != 3) {
        print('JwtUtils: Invalid token format - expected 3 parts, got ${parts.length}');
        return null;
      }
      
      // Check if token is expired
      if (JwtDecoder.isExpired(token)) {
        final expiration = JwtDecoder.getExpirationDate(token);
        print('JwtUtils: Token expired at ${expiration.toIso8601String()}');
        return null;
      }
      
      // Decode the token
      final decoded = JwtDecoder.decode(token);
      print('JwtUtils: Successfully decoded token for user: ${decoded['sub'] ?? 'unknown'}');
      print('JwtUtils: Token expires at: ${JwtDecoder.getExpirationDate(token).toIso8601String()}');
      
      return decoded;
    } catch (e) {
      print('JwtUtils.decodeToken error: $e');
      print('JwtUtils: Token content (first 20 chars): ${token.length > 20 ? '${token.substring(0, 20)}...' : token}');
      return null;
    }
  }

  // Get user ID from token
  static String? getUserId(String? token) {
    if (token == null || token.isEmpty) {
      print('JwtUtils: No token provided to getUserId');
      return null;
    }
    
    try {
      print('JwtUtils: Getting user ID from token');
      final decoded = decodeToken(token);
      if (decoded == null) {
        print('JwtUtils: Could not decode token to get user ID');
        return null;
      }
      
      // Try different possible user ID claims
      final userId = decoded['user_id'] ?? 
                    decoded['sub'] ?? 
                    decoded['userId'] ??
                    decoded['id'];
      
      print('JwtUtils: Found user ID claims: user_id=${decoded['user_id']}, sub=${decoded['sub']}, userId=${decoded['userId']}, id=${decoded['id']}');
      
      if (userId != null) {
        // Safely convert to string without type casting
        try {
          final userIdStr = userId.toString();
          print('JwtUtils: Successfully extracted user ID: $userIdStr');
          return userIdStr;
        } catch (e) {
          print('JwtUtils.getUserId conversion error: $e, userId: $userId (${userId.runtimeType})');
          return null;
        }
      }
      
      print('JwtUtils: No valid user ID found in token claims');
      return null;
    } catch (e) {
      print('JwtUtils.getUserId error: $e');
      return null;
    }
  }

  // Check if token is expired with improved error handling
  static bool isTokenExpired(String? token) {
    if (token == null || token.isEmpty) {
      print('JwtUtils: No token provided to check expiration');
      return true;
    }
    
    try {
      final isExpired = JwtDecoder.isExpired(token);
      if (isExpired) {
        final expiration = JwtDecoder.getExpirationDate(token);
        print('JwtUtils: Token expired at ${expiration.toIso8601String()}');
      } else {
        final expiration = JwtDecoder.getExpirationDate(token);
        final timeLeft = expiration.difference(DateTime.now());
        print('JwtUtils: Token is valid until ${expiration.toIso8601String()} (${timeLeft.inMinutes}m ${timeLeft.inSeconds.remainder(60)}s remaining)');
      }
      return isExpired;
    } catch (e) {
      print('JwtUtils: Error checking token expiration: $e');
      // If we can't check expiration, assume it's expired for safety
      return true;
    }
  }

  // Get token expiration date
  static DateTime? getTokenExpiration(String? token) {
    if (token == null || token.isEmpty) return null;
    try {
      return JwtDecoder.getExpirationDate(token);
    } catch (e) {
      return null;
    }
  }

  // Check if token has valid JWT format
  static bool isValidTokenFormat(String? token) {
    if (token == null || token.isEmpty) {
      print('JwtUtils: Empty or null token provided');
      return false;
    }
    
    try {
      // Basic JWT format check: three parts separated by dots
      final parts = token.split('.');
      if (parts.length != 3) {
        print('JwtUtils: Invalid token format - expected 3 parts, got ${parts.length}');
        return false;
      }
      
      // Check if parts are valid base64url encoded
      try {
        // Decode the header and payload to check if they're valid JSON
        final header = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[0]))));
        final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
        
        // Check for required JWT claims
        if (header is! Map || payload is! Map) {
          print('JwtUtils: Invalid JWT structure - header or payload is not an object');
          return false;
        }
        
        // Check for header type field (optional, can be 'JWT', 'jwt', or missing)
        if (header['typ'] != null && 
            header['typ'].toString().toUpperCase() != 'JWT') {
          print('JwtUtils: Invalid token type: ${header['typ']}');
          return false;
        }
        
        // Note: exp field is optional for refresh tokens
        // We only log a warning if it's missing, but don't fail validation
        if (payload['exp'] == null) {
          print('JwtUtils: Warning - Token missing expiration time (exp), might be a refresh token');
        }
        
        return true;
      } catch (e) {
        print('JwtUtils: Error validating token format: $e');
        return false;
      }
    } catch (e) {
      print('JwtUtils: Error checking token format: $e');
      return false;
    }
  }
}
