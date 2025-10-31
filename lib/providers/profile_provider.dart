import 'package:flutter/foundation.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/services/api_service.dart';

class ProfileProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Profile> _profiles = [];
  bool _isLoading = false;
  String? _error;
  int _currentPage = 1;
  bool _hasMore = true;
  final int _perPage = 10;

  List<Profile> get profiles => _profiles;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasMore => _hasMore;

  Future<void> loadProfiles({
    bool refresh = false,
    String? userType,
    String? profession,
    String? search,
    double? minRating,
    bool? available,
    String sort = 'newest',
    String? subject,
    bool debug = true, // Enable debug by default to get more logs
    bool requireAuth = false, // Whether authentication is required
  }) async {
    if (_isLoading) {
      print('Profile loading already in progress, skipping duplicate request');
      return;
    }
    
    if (refresh) {
      _currentPage = 1;
      _hasMore = true;
      _profiles = [];
      print('Refreshing profiles, resetting pagination');
    } else if (!_hasMore) {
      print('No more profiles to load');
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      print('Loading profiles: page=$_currentPage, perPage=$_perPage, requireAuth=$requireAuth');
      print('Filters - userType: $userType, profession: $profession, search: $search, minRating: $minRating, available: $available, sort: $sort, subject: $subject');
      
      final stopwatch = Stopwatch()..start();
      final response = await _apiService.getProfiles(
        page: _currentPage,
        perPage: _perPage,
        userType: userType,
        profession: profession,
        search: search,
        minRating: minRating,
        available: available,
        sort: sort,
        subject: subject,
        debug: debug,
        requireAuth: requireAuth,
      );
      stopwatch.stop();
      print('API call completed in ${stopwatch.elapsedMilliseconds}ms');

      print('API Response keys: ${response.keys}');
      if (debug) {
        print('Full API Response: $response');
      }

      if (response['success'] == true) {
        final List<dynamic> profilesData = response['profiles'] is List 
            ? response['profiles'] 
            : [];
            
        print('Fetched ${profilesData.length} profiles from API');
        
        if (profilesData.isEmpty) {
          print('No profiles found in the response');
          print('Response structure: ${response.keys}');
          if (response.containsKey('data') && response['data'] is List) {
            print('Found profiles in response.data instead');
            profilesData.addAll(response['data']);
          }
        }
        
        final List<Profile> newProfiles = [];
        int parseErrors = 0;
        
        // Safely parse each profile
        for (var profileData in profilesData) {
          try {
            if (profileData is Map<String, dynamic>) {
              newProfiles.add(Profile.fromJson(profileData));
            } else {
              print('Skipping invalid profile data (not a map): $profileData');
              parseErrors++;
            }
          } catch (e, stackTrace) {
            print('Error parsing profile: $e');
            print('Stack trace: $stackTrace');
            print('Problematic profile data: $profileData');
            parseErrors++;
          }
        }
        
        if (parseErrors > 0) {
          print('Encountered $parseErrors errors while parsing profiles');
        }

        if (refresh) {
          _profiles = newProfiles;
          print('Refreshed profiles list with ${newProfiles.length} items');
        } else {
          _profiles.addAll(newProfiles);
          print('Added ${newProfiles.length} profiles to existing list (total: ${_profiles.length})');
        }

        // Update pagination info
        final totalItems = response['total'] as int? ?? 0;
        final currentPage = response['page'] as int? ?? _currentPage;
        final itemsPerPage = response['perPage'] as int? ?? _perPage;
        final totalPages = response['totalPages'] as int? ?? 1;
        
        _hasMore = (newProfiles.length >= itemsPerPage) && 
                  (currentPage < totalPages);
                  
        if (newProfiles.isNotEmpty) {
          _currentPage = currentPage + 1;
        }
        
        print('Pagination - Total: $totalItems, Current Page: $currentPage, Per Page: $itemsPerPage, Total Pages: $totalPages, Has More: $_hasMore');
        print('Total profiles after update: ${_profiles.length}');
        
        if (_profiles.isEmpty) {
          print('WARNING: No profiles available after parsing. Check API response format.');
          print('Response keys: ${response.keys}');
          if (response.containsKey('data')) {
            print('Response data type: ${response['data'].runtimeType}');
          }
        }
      } else if (response['requiresLogin'] == true) {
        _error = 'Please log in to view profiles';
        print('Authentication required: ${response['error']}');
      } else {
        _error = response['error']?.toString() ?? 'Failed to load profiles';
        print('Error loading profiles: $_error');
        if (response.containsKey('statusCode')) {
          print('Status code: ${response['statusCode']}');
        }
      }
    } catch (e, stackTrace) {
      _error = 'An error occurred while loading profiles: ${e.toString()}';
      print('Error in loadProfiles: $e');
      print('Stack trace: $stackTrace');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshProfiles() async {
    await loadProfiles(refresh: true);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
