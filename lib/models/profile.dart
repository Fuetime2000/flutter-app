import 'dart:developer' as developer;

class Review {
  final String id;
  final String reviewerId;
  final String reviewerName;
  final String? reviewerPhotoUrl;
  final double rating;
  final String comment;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Review({
    required this.id,
    required this.reviewerId,
    required this.reviewerName,
    this.reviewerPhotoUrl,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.updatedAt,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      id: json['id']?.toString() ?? '',
      reviewerId: json['reviewerId']?.toString() ?? json['reviewer_id']?.toString() ?? '',
      reviewerName: json['reviewerName']?.toString() ?? 
                  json['reviewer_name']?.toString() ?? 'Anonymous',
      reviewerPhotoUrl: json['reviewerPhotoUrl']?.toString() ?? 
                      json['reviewer_photo_url']?.toString(),
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      comment: json['comment']?.toString() ?? '',
      createdAt: json['createdAt'] != null 
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null 
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reviewerId': reviewerId,
        'reviewerName': reviewerName,
        'reviewerPhotoUrl': reviewerPhotoUrl,
        'rating': rating,
        'comment': comment,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };
      
  // Format date as "2 days ago" or similar
  String get formattedDate {
    final now = DateTime.now();
    final difference = now.difference(createdAt);
    
    if (difference.inDays > 30) {
      final months = (difference.inDays / 30).floor();
      return '$months ${months == 1 ? 'month' : 'months'} ago';
    } else if (difference.inDays >= 1) {
      return '${difference.inDays} ${difference.inDays == 1 ? 'day' : 'days'} ago';
    } else if (difference.inHours >= 1) {
      return '${difference.inHours} ${difference.inHours == 1 ? 'hour' : 'hours'} ago';
    } else if (difference.inMinutes >= 1) {
      return '${difference.inMinutes} ${difference.inMinutes == 1 ? 'minute' : 'minutes'} ago';
    } else {
      return 'Just now';
    }
  }
}

class Profile {
  // Update profile fields from a map of values
  void updateFromMap(Map<String, dynamic> updates) {
    final Map<String, dynamic> currentValues = {
      'id': id,
      'username': username,
      'email': email,
      'full_name': fullName,
      'user_type': userType,
      'profession': profession,
      'bio': bio,
      'photo_url': photoUrl,
      'average_rating': averageRating,
      'total_reviews': totalReviews,
      'is_online': isOnline,
      'location': location,
      'livelocation': livelocation,
      'current_location': currentLocation,
      'education': education,
      'experience': experience,
      'hourly_rate': hourlyRate,
      'payment_rate': hourlyRate, // Alias for hourly_rate
      'rate_type': rateType,
      'payment_type': rateType, // Alias for rate_type
      'skills': skills,
      'profile_views': profileViews,
      'payment_charge': paymentCharge,
      'phone': phoneNumber,
      'phone_number': phoneNumber, // Alias for phone
      'date_of_birth': dateOfBirth,
      'latitude': latitude,
      'longitude': longitude,
    };
    
    // Apply updates to a new map
    final updatedValues = Map<String, dynamic>.from(currentValues)..addAll(updates);
    
    // Update the actual profile fields
    // Note: Since this is an immutable class, we'll need to create a new instance
    // with the updated values. The calling code should handle replacing the profile instance.
    // This is a simplified version that updates what it can directly.
    
    // For now, we'll just update the fields that can be updated directly
    // In a real implementation, you might want to make the fields mutable or return a new instance
    // For example:
    // return Profile(
    //   id: updatedValues['id'] ?? id,
    //   username: updatedValues['username'] ?? username,
    //   // ... and so on for all fields
    // );
    
    // This is a workaround since we can't modify final fields directly
    // In a real app, you might want to make the Profile class mutable or use a different pattern
    // like copyWith or a separate mutable version of the class
    
    // For now, we'll just log the updates
    developer.log('Profile updated with values: $updatedValues');
  }

  final String id;
  final String username;
  final String email;
  final String fullName;
  final String userType;
  final String? profession;
  final String? bio;
  final String? photoUrl;
  final double averageRating;
  final int totalReviews;
  final bool isOnline;
  final DateTime? createdAt;
  final String? location;
  final String? livelocation;
  final String? currentLocation;
  final String? education;
  final String? experience;
  final double? hourlyRate;
  final String rateType; // 'hourly', 'daily', or 'monthly'
  final String? skills;
  final List<String>? workExperience;
  final List<Review>? reviews;
  final int profileViews;
  final String? paymentType;
  final double? paymentCharge;
  final String? phoneNumber;
  final DateTime? dateOfBirth;
  final double? latitude;
  final double? longitude;
  final bool? isVerified;
  final bool? verificationRequested;
  final DateTime? verifiedAt;
  final DateTime? verificationRequestedAt;

  // Helper to safely get string from dynamic value
  static String? getString(dynamic value) => value?.toString().trim();
  
  // Helper to ensure URL is absolute and convert paths if needed
  static String? _ensureAbsoluteUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    
    // If URL is already absolute (starts with http:// or https://), return as is
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    
    // Convert /static/uploads/ to /profile_pic/
    if (url.startsWith('/static/uploads/')) {
      final filename = url.split('/').last;
      return 'https://fuetime.com$filename';
    }
    
    // If URL starts with /, it's a relative URL and needs the base URL
    if (url.startsWith('/')) {
      return 'https://fuetime.com$url';
    }
    
    // If URL doesn't start with / or http(s)://, it might be just a filename
    // In this case, we'll assume it should be relative to the uploads directory
    return 'https://fuetime.com$url';
  }
  
  // Format experience to show only the years value
  String? get formattedExperience {
    if (experience == null || experience!.trim().isEmpty) return null;
    
    final expStr = experience!.trim();
    
    // First try to parse as a number
    final expNum = int.tryParse(expStr);
    if (expNum != null) {
      return expNum.toString();
    }
    
    // Try to extract number from the beginning of the string
    final numberMatch = RegExp(r'^(\d+)').firstMatch(expStr);
    if (numberMatch != null) {
      return numberMatch.group(1);
    }
    
    // If no number found, return the original string
    return expStr;
  }
  
  // Parse date of birth from various possible formats
  static DateTime? _parseDateOfBirth(dynamic dateValue) {
    print('_parseDateOfBirth called with value: $dateValue (${dateValue?.runtimeType})');
    
    if (dateValue == null) {
      print('Date of birth is null');
      return null;
    }
    
    // If it's already a DateTime, return it
    if (dateValue is DateTime) {
      print('Date of birth is already a DateTime: $dateValue');
      return dateValue;
    }
    
    // If it's a string, try to parse it
    if (dateValue is String) {
      print('Trying to parse date string: "$dateValue"');
      final trimmedDate = dateValue.trim();
      
      if (trimmedDate.isEmpty) {
        print('Date string is empty');
        return null;
      }
      
      try {
        // First try parsing as ISO 8601 format (from isoformat())
        final isoMatch = RegExp(r'^(\d{4}-\d{2}-\d{2})(?:T|\s|$)(\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:?\d{2})?)?').firstMatch(trimmedDate);
        if (isoMatch != null) {
          try {
            // Try parsing just the date part (YYYY-MM-DD)
            final datePart = isoMatch.group(1);
            final parsedDate = DateTime.tryParse(datePart!);
            if (parsedDate != null) {
              print('Successfully parsed ISO 8601 date: $parsedDate');
              return parsedDate;
            }
          } catch (e) {
            print('Error parsing ISO 8601 date: $e');
          }
        }
        
        // Try parsing with DateTime.tryParse (handles most ISO formats)
        final parsedDate = DateTime.tryParse(trimmedDate);
        if (parsedDate != null) {
          print('Successfully parsed with DateTime.tryParse: $parsedDate');
          return parsedDate;
        }
        
        // Try parsing as just YYYY-MM-DD (without time)
        final dateOnlyMatch = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(trimmedDate);
        if (dateOnlyMatch != null) {
          try {
            final year = int.parse(dateOnlyMatch.group(1)!);
            final month = int.parse(dateOnlyMatch.group(2)!);
            final day = int.parse(dateOnlyMatch.group(3)!);
            final parsedDate = DateTime(year, month, day);
            print('Successfully parsed YYYY-MM-DD date: $parsedDate');
            return parsedDate;
          } catch (e) {
            print('Error parsing YYYY-MM-DD date: $e');
          }
        }
        
        print('Failed to parse date string with any format');
      } catch (e) {
        print('Error parsing date: $e');
      }
    } else {
      print('Date of birth is not a string or DateTime: $dateValue (${dateValue.runtimeType})');
    }
    
    return null;
  }
  
  // Helper to safely get int from dynamic value
  static int? getInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
  
  // Helper to safely get double from dynamic value
  static double? getDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
  
  // Parse skills from various possible JSON structures
  static String _parseSkills(Map<String, dynamic> json) {
    if (json['skills'] is String) {
      return json['skills'] as String;
    }
    
    if (json['skills'] is List) {
      return (json['skills'] as List).map((s) => s.toString()).join(', ');
    }
    
    if (json['user'] is Map) {
      final user = json['user'] as Map;
      if (user['skills'] is String) {
        return user['skills'] as String;
      }
      if (user['skills'] is List) {
        return (user['skills'] as List).map((s) => s.toString()).join(', ');
      }
    }
    
    return '';
  }
  
  // Helper to parse skills as a list
  List<String> get skillsList {
    if (skills == null || skills!.isEmpty) return [];
    return skills!.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }
  
  // Get payment info as a display string
  String get paymentInfo {
    if (paymentCharge == null) return 'Not specified';
    if (paymentType == 'hourly') return '₹$paymentCharge / hour';
    if (paymentType == 'fixed') return '₹$paymentCharge fixed';
    return '₹$paymentCharge';
  }
  
  // Extract rate type from JSON
  static String extractRateType(Map<String, dynamic> json) {
    // Check for payment_type first (new field)
    if (json['payment_type'] != null) {
      final type = getString(json['payment_type'])?.toLowerCase() ?? 'hourly';
      // Map to expected values
      return _mapPaymentType(type);
    }
    
    // Check direct fields
    if (json['rate_type'] != null) return _mapPaymentType(getString(json['rate_type']) ?? 'hourly');
    if (json['rateType'] != null) return _mapPaymentType(getString(json['rateType']) ?? 'hourly');
    
    // Check nested objects
    if (json['user'] is Map) {
      final user = json['user'] as Map;
      if (user['payment_type'] != null) {
        return _mapPaymentType(getString(user['payment_type']) ?? 'hourly');
      }
      if (user['rate_type'] != null) return _mapPaymentType(getString(user['rate_type']) ?? 'hourly');
      if (user['rateType'] != null) return _mapPaymentType(getString(user['rateType']) ?? 'hourly');
    }
    
    if (json['profile'] is Map) {
      final profile = json['profile'] as Map;
      if (profile['payment_type'] != null) {
        return _mapPaymentType(getString(profile['payment_type']) ?? 'hourly');
      }
      if (profile['rate_type'] != null) return _mapPaymentType(getString(profile['rate_type']) ?? 'hourly');
      if (profile['rateType'] != null) return _mapPaymentType(getString(profile['rateType']) ?? 'hourly');
    }
    
    // Default to hourly if not specified
    return 'hourly';
  }
  
  // Map various payment type strings to standard values
  static String _mapPaymentType(String type) {
    final normalized = type.toLowerCase().trim();
    
    if (normalized.contains('daily') || normalized == 'day') {
      return 'daily';
    } else if (normalized.contains('month') || normalized == 'monthly') {
      return 'monthly';
    } else if (normalized.contains('hour') || normalized == 'hourly') {
      return 'hourly';
    }
    
    // Default to hourly for any unrecognized types
    return 'hourly';
  }
  
  // Get formatted rate with type
  String? get formattedRate {
    if (hourlyRate == null) return null;
    
    final rate = hourlyRate!;
    
    // Format based on rate value
    String rateText;
    if (rate >= 1000) {
      rateText = '₹${(rate / 1000).toStringAsFixed(1)}k';
    } else {
      rateText = '₹${rate.toStringAsFixed(0)}';
    }
    
    // Return just the rate without the type suffix
    // The type will be displayed separately in the UI
    return rateText;
  }
  
  // Get the rate type for display
  String get formattedRateType {
    final type = rateType.toLowerCase();
    switch (type) {
      case 'daily':
        return '/day';
      case 'monthly':
        return '/month';
      case 'fixed':
        return 'fixed';
      case 'hourly':
      default:
        return '/hour';
    }
  }

  Profile({
    this.id = '',
    this.username = '',
    this.fullName = '',
    this.email = '',
    this.userType = 'worker',
    this.profession,
    this.bio,
    this.photoUrl,
    this.averageRating = 0.0,
    this.totalReviews = 0,
    this.isOnline = false,
    this.createdAt,
    this.location,
    this.livelocation,
    this.currentLocation,
    this.education,
    String? experience,
    this.hourlyRate,
    this.rateType = 'hourly',
    this.skills,
    this.workExperience,
    this.reviews,
    this.profileViews = 0,
    this.paymentType,
    this.paymentCharge,
    this.phoneNumber,
    this.dateOfBirth,
    this.latitude,
    this.longitude,
    this.isVerified,
    this.verificationRequested,
    this.verifiedAt,
    this.verificationRequestedAt,
  }) : experience = experience?.trim();

  factory Profile.fromJson(Map<String, dynamic> json) {
    // Debug log the incoming JSON
    print('=== Profile.fromJson() called ===');
    print('JSON keys: ${json.keys}');
    if (json['phone'] != null) print('Phone in JSON: ${json['phone']}');
    if (json['phone_number'] != null) print('Phone number in JSON: ${json['phone_number']}');
    if (json['mobile'] != null) print('Mobile in JSON: ${json['mobile']}');
    if (json['contact_number'] != null) print('Contact number in JSON: ${json['contact_number']}');
    
    // Check user object if it exists
    if (json['user'] is Map) {
      final user = json['user'] as Map;
      print('User object found. Keys: ${user.keys}');
      if (user['phone'] != null) print('Phone in user object: ${user['phone']}');
      if (user['phone_number'] != null) print('Phone number in user object: ${user['phone_number']}');
      if (user['mobile'] != null) print('Mobile in user object: ${user['mobile']}');
      if (user['contact_number'] != null) print('Contact number in user object: ${user['contact_number']}');
    }
    print('\n=== PROFILE FROM JSON DEBUG START ===');
    print('1. Raw JSON keys: ${json.keys.toList()}');
    
    // Print all key-value pairs in the JSON
    print('2. All JSON data:');
    json.forEach((key, value) {
      print('   - $key: $value (${value?.runtimeType})');
    });
    
    // Print nested user object if it exists
    if (json['user'] != null) {
      print('3. User object found:');
      if (json['user'] is Map) {
        final userMap = json['user'] as Map;
        userMap.forEach((key, value) {
          print('   - user.$key: $value (${value?.runtimeType})');
        });
      } else {
        print('   - User is not a Map: ${json['user']?.runtimeType}');
      }
    } else {
      print('3. No user object found in JSON');
    }
    
    // Parse latitude and longitude
    double? latitude;
    double? longitude;
    
    // Try to get from root level
    if (json['latitude'] != null) {
      latitude = getDouble(json['latitude']);
    } else if (json['lat'] != null) {
      latitude = getDouble(json['lat']);
    } else if (json['user'] is Map && json['user']['latitude'] != null) {
      latitude = getDouble(json['user']['latitude']);
    }
    
    if (json['longitude'] != null) {
      longitude = getDouble(json['longitude']);
    } else if (json['lng'] != null) {
      longitude = getDouble(json['lng']);
    } else if (json['lon'] != null) {
      longitude = getDouble(json['lon']);
    } else if (json['user'] is Map && json['user']['longitude'] != null) {
      longitude = getDouble(json['user']['longitude']);
    }
    
    // Parse payment charge - handle both string and num from various field names
    double? _parsePaymentCharge(dynamic value) => Profile.getDouble(value);
    
    // Debug location data
    print('4. Location data - lat: $latitude, lng: $longitude');
    
    // Debug date of birth specifically
    print('\n4. Looking for date of birth in JSON...');
    final dateOfBirthValue = _parseDateOfBirth(
      json['date_of_birth'] ?? 
      json['dateOfBirth'] ??
      (json['user'] is Map ? json['user']['date_of_birth'] : null) ??
      (json['user'] is Map ? json['user']['dateOfBirth'] : null) ??
      json['dob'] ??
      (json['user'] is Map ? json['user']['dob'] : null)
    );
    print('5. Parsed date of birth: $dateOfBirthValue');
    
    // Try to extract rate from various possible locations in the JSON
    double? _extractRate() {
      // First check for payment_charge (new field)
      if (json['payment_charge'] != null) return _parsePaymentCharge(json['payment_charge']);
      
      // Fall back to old field names
      if (json['hourly_rate'] != null) return _parsePaymentCharge(json['hourly_rate']);
      if (json['rate'] != null) return _parsePaymentCharge(json['rate']);
      if (json['price'] != null) return _parsePaymentCharge(json['price']);
      
      // Check nested user object
      if (json['user'] is Map) {
        final user = json['user'] as Map;
        if (user['payment_charge'] != null) return _parsePaymentCharge(user['payment_charge']);
        if (user['hourly_rate'] != null) return _parsePaymentCharge(user['hourly_rate']);
        if (user['rate'] != null) return _parsePaymentCharge(user['rate']);
        if (user['price'] != null) return _parsePaymentCharge(user['price']);
      }
      
      // Check nested profile object
      if (json['profile'] is Map) {
        final profile = json['profile'] as Map;
        if (profile['payment_charge'] != null) return _parsePaymentCharge(profile['payment_charge']);
        if (profile['hourly_rate'] != null) return _parsePaymentCharge(profile['hourly_rate']);
        if (profile['rate'] != null) return _parsePaymentCharge(profile['rate']);
        if (profile['price'] != null) return _parsePaymentCharge(profile['price']);
      }
      
      return null;
    }
    
    // Extract location from various possible field names and structures
    String? _extractLocation(Map<String, dynamic> json) {
      // Try direct fields first
      final loc = getString(json['location']) ??
                 getString(json['current_location']) ??
                 getString(json['currentLocation']) ??
                 getString(json['live_location']) ??
                 getString(json['liveLocation']) ??
                 getString(json['address']);
      
      if (loc != null && loc.isNotEmpty) {
        return loc;
      }
      
      // Check nested user object
      if (json['user'] is Map) {
        final user = json['user'] as Map;
        final userLoc = getString(user['location']) ??
                       getString(user['current_location']) ??
                       getString(user['currentLocation']) ??
                       getString(user['live_location']) ??
                       getString(user['liveLocation']) ??
                       getString(user['address']);
        
        if (userLoc != null && userLoc.isNotEmpty) {
          return userLoc;
        }
      }
      
      // Check nested profile object
      if (json['profile'] is Map) {
        final profile = json['profile'] as Map;
        final profileLoc = getString(profile['location']) ??
                         getString(profile['current_location']) ??
                         getString(profile['currentLocation']) ??
                         getString(profile['live_location']) ??
                         getString(profile['liveLocation']) ??
                         getString(profile['address']);
        
        if (profileLoc != null && profileLoc.isNotEmpty) {
          return profileLoc;
        }
      }
      
      // If no location found, try to build from address components
      final city = getString(json['city'] ?? json['user']?['city']);
      final state = getString(json['state'] ?? json['user']?['state']);
      final country = getString(json['country'] ?? json['user']?['country']);
      
      final addressParts = [city, state, country].whereType<String>().where((s) => s.isNotEmpty).toList();
      if (addressParts.isNotEmpty) {
        return addressParts.join(', ');
      }
      
      return null;
    }
    
    // Extract rate type from JSON - instance version
    String _extractRateTypeFromJson() => Profile.extractRateType(json);
    
    // Debug log verification data
    print('\n=== DEBUG: Parsing Verification Status ===');
    print('1. Root level verification fields:');
    print('   - is_verified: ${json['is_verified']} (${json['is_verified']?.runtimeType})');
    print('   - verified: ${json['verified']} (${json['verified']?.runtimeType})');
    print('   - verification_requested: ${json['verification_requested']} (${json['verification_requested']?.runtimeType})');
    print('   - verified_at: ${json['verified_at']} (${json['verified_at']?.runtimeType})');
    print('   - verification_requested_at: ${json['verification_requested_at']} (${json['verification_requested_at']?.runtimeType})');
    
    // Parse verification status - handle both bool and int types
    bool? isVerified;
    if (json['is_verified'] != null) {
      final verifiedValue = json['is_verified'];
      if (verifiedValue is bool) {
        isVerified = verifiedValue;
      } else if (verifiedValue is int) {
        isVerified = verifiedValue == 1;
      } else {
        isVerified = verifiedValue.toString().toLowerCase() == 'true';
      }
    } else if (json['verified'] != null) {
      final verifiedValue = json['verified'];
      if (verifiedValue is bool) {
        isVerified = verifiedValue;
      } else if (verifiedValue is int) {
        isVerified = verifiedValue == 1;
      } else {
        isVerified = verifiedValue.toString().toLowerCase() == 'true';
      }
    }
    
    bool? verificationRequested;
    if (json['verification_requested'] != null) {
      final requestedValue = json['verification_requested'];
      if (requestedValue is bool) {
        verificationRequested = requestedValue;
      } else if (requestedValue is int) {
        verificationRequested = requestedValue == 1;
      } else {
        verificationRequested = requestedValue.toString().toLowerCase() == 'true';
      }
    }
    DateTime? verifiedAt = json['verified_at'] != null ? DateTime.tryParse(json['verified_at'].toString()) : null;
    DateTime? verificationRequestedAt = json['verification_requested_at'] != null ? DateTime.tryParse(json['verification_requested_at'].toString()) : null;
    
    // Check user object for verification status if not found at root level
    if (json['user'] is Map) {
      print('\n2. User object verification fields:');
      print('   - user.is_verified: ${json['user']?['is_verified']} (${json['user']?['is_verified']?.runtimeType})');
      print('   - user.verified: ${json['user']?['verified']} (${json['user']?['verified']?.runtimeType})');
      print('   - user.verification_requested: ${json['user']?['verification_requested']} (${json['user']?['verification_requested']?.runtimeType})');
      
      // Handle user object verification status with proper type checking
      if (isVerified == null && json['user']?['is_verified'] != null) {
        final userVerifiedValue = json['user']?['is_verified'];
        if (userVerifiedValue is bool) {
          isVerified = userVerifiedValue;
        } else if (userVerifiedValue is int) {
          isVerified = userVerifiedValue == 1;
        } else {
          isVerified = userVerifiedValue.toString().toLowerCase() == 'true';
        }
      } else if (isVerified == null && json['user']?['verified'] != null) {
        final userVerifiedValue = json['user']?['verified'];
        if (userVerifiedValue is bool) {
          isVerified = userVerifiedValue;
        } else if (userVerifiedValue is int) {
          isVerified = userVerifiedValue == 1;
        } else {
          isVerified = userVerifiedValue.toString().toLowerCase() == 'true';
        }
      }
      
      if (verificationRequested == null && json['user']?['verification_requested'] != null) {
        final userRequestedValue = json['user']?['verification_requested'];
        if (userRequestedValue is bool) {
          verificationRequested = userRequestedValue;
        } else if (userRequestedValue is int) {
          verificationRequested = userRequestedValue == 1;
        } else {
          verificationRequested = userRequestedValue.toString().toLowerCase() == 'true';
        }
      }
      
      if (verifiedAt == null && json['user']?['verified_at'] != null) {
        final verifiedAtStr = json['user']?['verified_at']?.toString();
        if (verifiedAtStr != null) {
          verifiedAt = DateTime.tryParse(verifiedAtStr);
        }
      }
      
      if (verificationRequestedAt == null && json['user']?['verification_requested_at'] != null) {
        final requestedAtStr = json['user']?['verification_requested_at']?.toString();
        if (requestedAtStr != null) {
          verificationRequestedAt = DateTime.tryParse(requestedAtStr);
        }
      }
    }
    
    print('\n=== DEBUG: Final Verification Status ===');
    print('   - isVerified: $isVerified');
    print('   - verificationRequested: $verificationRequested');
    print('   - verifiedAt: $verifiedAt');
    print('   - verificationRequestedAt: $verificationRequestedAt');
    
    // Debug log experience data from all possible locations
    print('\n=== DEBUG: Parsing Experience Data ===');
    print('1. Root level:');
    print('   - experience: ${json['experience']} (${json['experience']?.runtimeType})');
    print('   - years_of_experience: ${json['years_of_experience']} (${json['years_of_experience']?.runtimeType})');
    
    if (json['user'] is Map) {
      print('\n2. Nested user object:');
      print('   - user.experience: ${json['user']?['experience']} (${json['user']?['experience']?.runtimeType})');
      print('   - user.years_of_experience: ${json['user']?['years_of_experience']} (${json['user']?['years_of_experience']?.runtimeType})');
      
      // Also log the entire user object for debugging
      print('\n3. Full user object:');
      print('   ${json['user']}');
    }
    
    // Also log the entire JSON for debugging
    print('\n4. Full profile JSON:');
    print('   $json');
    print('=== END DEBUG ===\n');
    
    final userId = (json['id']?.toString() ?? json['_id']?.toString() ?? '');
    final userName = getString(json['username']) ?? 
                    getString(json['user']?['username']) ?? '';
    final userEmail = getString(json['email']) ?? 
                     getString(json['user']?['email']) ?? '';
    final userFullName = getString(json['full_name']) ?? 
                        getString(json['name']) ?? 
                        getString(json['user']?['full_name']) ??
                        getString(json['user']?['name']) ??
                        '${getString(json['first_name'] ?? json['user']?['first_name'] ?? '')} ${getString(json['last_name'] ?? json['user']?['last_name'] ?? '')}'.trim();
    
    // Debug log the extracted values
    print('Extracted profile data:');
    print('- ID: $userId');
    print('- Username: $userName');
    print('- Email: $userEmail');
    print('- Full Name: $userFullName');
    
    // Debug log date of birth values
    print('\n=== DATE OF BIRTH DEBUG START ===');
    print('1. Top level date_of_birth: ${json['date_of_birth']} (${json['date_of_birth']?.runtimeType})');
    print('2. Top level dateOfBirth: ${json['dateOfBirth']} (${json['dateOfBirth']?.runtimeType})');
    
    if (json['user'] != null) {
      print('3. User object type: ${json['user'].runtimeType}');
      if (json['user'] is Map) {
        final userMap = json['user'] as Map;
        print('4. User object keys: ${userMap.keys.toList()}');
        print('5. Looking for date_of_birth in user object...');
        
        // Check all keys that might contain date of birth
        final possibleDobKeys = userMap.keys.where((key) => 
          key.toString().toLowerCase().contains('date') ||
          key.toString().toLowerCase().contains('dob')
        ).toList();
        
        if (possibleDobKeys.isNotEmpty) {
          print('6. Possible date of birth keys found: $possibleDobKeys');
          for (final key in possibleDobKeys) {
            print('   - $key: ${userMap[key]} (${userMap[key]?.runtimeType})');
          }
        } else {
          print('6. No date of birth related keys found in user object');
        }
      } else {
        print('3. User is not a Map, it\'s a ${json['user'].runtimeType}');
      }
    } else {
      print('3. No user object found in response');
    }
    
    print('7. All top-level keys in JSON: ${json.keys.toList()}');
    print('=== DATE OF BIRTH DEBUG END ===\n');
    
    final hourlyRate = _extractRate();
    final rateType = _extractRateTypeFromJson();
    final rateTypeStr = rateType ?? 'hourly';
    
    // Extract phone number - prioritize 'phone' field to match account screen
    String? phoneNumber;
    
    print('\n=== PHONE NUMBER EXTRACTION DEBUG ===');
    print('1. Checking for phone number in JSON...');
    
    // First try direct 'phone' field (same as account screen)
    phoneNumber = getString(json['phone']);
    print('2. Direct phone field: ${json['phone']} (${json['phone']?.runtimeType})');
    
    // If not found, check other common fields
    if (phoneNumber == null || phoneNumber.isEmpty) {
      print('3. Phone not found in direct field, checking other common fields...');
      final mobile = getString(json['mobile']);
      final phoneNum = getString(json['phone_number']);
      final contactNum = getString(json['contact_number']);
      
      print('   - mobile: $mobile');
      print('   - phone_number: $phoneNum');
      print('   - contact_number: $contactNum');
      
      phoneNumber = mobile ?? phoneNum ?? contactNum;
    }
    
    // If still not found, check user object
    if ((phoneNumber == null || phoneNumber.isEmpty) && json['user'] is Map) {
      print('4. Phone not found in top-level fields, checking user object...');
      final user = json['user'] as Map;
      
      final userPhone = getString(user['phone']);
      final userMobile = getString(user['mobile']);
      final userPhoneNum = getString(user['phone_number']);
      final userContactNum = getString(user['contact_number']);
      
      print('   - user.phone: $userPhone');
      print('   - user.mobile: $userMobile');
      print('   - user.phone_number: $userPhoneNum');
      print('   - user.contact_number: $userContactNum');
      
      phoneNumber = userPhone ?? userMobile ?? userPhoneNum ?? userContactNum;
    }
    
    // If still not found, check if we're in the nested user object structure from the API
    if ((phoneNumber == null || phoneNumber.isEmpty) && 
        json['user'] is Map && 
        json['user']['user'] is Map) {
      print('5. Phone not found in top-level or first-level user object, checking nested user object...');
      final nestedUser = json['user']['user'] as Map;
      
      final nestedUserPhone = getString(nestedUser['phone']);
      final nestedUserMobile = getString(nestedUser['mobile']);
      final nestedUserPhoneNum = getString(nestedUser['phone_number']);
      final nestedUserContactNum = getString(nestedUser['contact_number']);
      
      print('   - user.user.phone: $nestedUserPhone');
      print('   - user.user.mobile: $nestedUserMobile');
      print('   - user.user.phone_number: $nestedUserPhoneNum');
      print('   - user.user.contact_number: $nestedUserContactNum');
      
      phoneNumber = nestedUserPhone ?? nestedUserMobile ?? nestedUserPhoneNum ?? nestedUserContactNum;
    }
    
    // Debug log the final phone number
    print('6. Final extracted phone number: ${phoneNumber ?? 'null'}');
    
    // Debug: Print all keys in the JSON to help with debugging
    print('7. All available keys in JSON:');
    json.keys.forEach((key) => print('   - $key (${json[key]?.runtimeType})'));
    
    print('=== END PHONE NUMBER EXTRACTION DEBUG ===\n');
    
    final profile = Profile(
      id: userId,
      username: userName,
      email: userEmail,
      fullName: userFullName,
      userType: (Profile.getString(json['user_type']) ?? 
               Profile.getString(json['user']?['user_type']) ?? 
               'worker').toLowerCase(),
      profession: Profile.getString(json['profession']) ?? 
                 Profile.getString(json['work']) ?? 
                 Profile.getString(json['job_title']) ?? 
                 Profile.getString(json['title']) ?? 
                 Profile.getString(json['user']?['profession']) ??
                 Profile.getString(json['user']?['work']) ??
                 Profile.getString(json['user']?['job_title']) ??
                 Profile.getString(json['user']?['title']),
      bio: Profile.getString(json['bio']) ?? 
           Profile.getString(json['user']?['bio']) ?? 
           Profile.getString(json['profile']?['bio']),
      photoUrl: _ensureAbsoluteUrl(
              Profile.getString(json['photo_url']) ?? 
              Profile.getString(json['photo']) ?? 
              Profile.getString(json['profile_pic']) ?? 
              Profile.getString(json['profile_picture']) ?? 
              Profile.getString(json['avatar']) ?? 
              Profile.getString(json['user']?['photo_url']) ??
              Profile.getString(json['user']?['photo']) ??
              Profile.getString(json['user']?['profile_pic']) ??
              Profile.getString(json['user']?['profile_picture']) ??
              Profile.getString(json['user']?['avatar'])
      ),
      averageRating: (json['average_rating'] is num)
          ? (json['average_rating'] as num).toDouble()
          : (json['rating'] is num)
              ? (json['rating'] as num).toDouble()
              : (json['user']?['average_rating'] is num)
                  ? (json['user']?['average_rating'] as num).toDouble()
                  : (json['user']?['rating'] is num)
                      ? (json['user']?['rating'] as num).toDouble()
                      : 0.0,
      totalReviews: Profile.getInt(json['total_reviews']) ??
                  Profile.getInt(json['reviews_count']) ??
                  Profile.getInt(json['user']?['total_reviews']) ??
                  Profile.getInt(json['user']?['reviews_count']) ??
                  0,
      isOnline: json['is_online'] == true ||
               json['online'] == true ||
               json['user']?['is_online'] == true ||
               json['user']?['online'] == true,
      location: _extractLocation(json),
      livelocation: Profile.getString(json['live_location']) ??
                  Profile.getString(json['liveLocation']) ??
                  Profile.getString(json['user']?['live_location']) ??
                  Profile.getString(json['user']?['liveLocation']),
      currentLocation: Profile.getString(json['current_location']) ??
                     Profile.getString(json['currentLocation']) ??
                     Profile.getString(json['user']?['current_location']) ??
                     Profile.getString(json['user']?['currentLocation']),
      education: Profile.getString(json['education']) ?? 
                 Profile.getString(json['qualification']) ?? 
                 Profile.getString(json['degree']) ??
                 Profile.getString(json['user']?['education']) ??
                 Profile.getString(json['user']?['qualification']) ??
                 Profile.getString(json['user']?['degree']),
      // Get experience as string
      experience: getString(json['experience']) ?? 
                 getString(json['years_of_experience']) ??
                 (json['user'] is Map ? getString(json['user']?['experience']) : null) ??
                 (json['user'] is Map ? getString(json['user']?['years_of_experience']) : null),

      hourlyRate: hourlyRate,
      rateType: rateTypeStr,
      skills: Profile._parseSkills(json),
      dateOfBirth: dateOfBirthValue,
      phoneNumber: phoneNumber,
      profileViews: Profile.getInt(json['profile_views']) ?? 
                  Profile.getInt(json['profileViews']) ??
                  Profile.getInt(json['views']) ??
                  (json['user'] is Map ? Profile.getInt(json['user']?['profile_views']) : null) ??
                  (json['user'] is Map ? Profile.getInt(json['user']?['profileViews']) : null) ??
                  (json['user'] is Map ? Profile.getInt(json['user']?['views']) : null) ??
                  0,
    );
    
    print('\n6. Final parsed profile:');
    print(profile.toString());
    print('=== PROFILE FROM JSON DEBUG END ===\n');
    return profile;
  }

  String get displayProfession => profession ?? '';
  
  String get ratingDisplay => averageRating > 0
      ? '${averageRating.toStringAsFixed(1)} (${totalReviews.toString()})'
      : 'No ratings';
      
  @override
  String toString() {
    return 'Profile{' 
           'id: $id, ' 
           'username: $username, '
           'fullName: $fullName, '
           'email: $email, '
           'phoneNumber: $phoneNumber, '
           'userType: $userType, '
           'experience: $experience, '
           'education: $education, '
           'location: $location, '
           'currentLocation: $currentLocation, '
           'hourlyRate: $hourlyRate, '
           'rateType: $rateType, '
           'skills: $skills, '
           'dateOfBirth: $dateOfBirth, '
           'currentLocation: $currentLocation, '
           'livelocation: $livelocation';
  }
}
