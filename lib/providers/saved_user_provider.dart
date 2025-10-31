import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/services/api_service.dart';

class SavedUserProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  List<Profile> _savedUsers = [];
  bool _isLoading = false;
  String? _error;

  List<Profile> get savedUsers => _savedUsers;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool isUserSaved(String userId) {
    // Convert both IDs to strings for comparison to avoid type mismatches
    final userIdStr = userId.toString();
    
    // Use any() for efficient lookup - stops at first match
    return _savedUsers.any((user) => user.id.toString() == userIdStr);
  }

  Future<void> fetchSavedUsers() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _savedUsers = await _apiService.getSavedUsers();
    } catch (e, stackTrace) {
      developer.log('Error fetching saved users', error: e, stackTrace: stackTrace);
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>> toggleSaveUser(String userId, {required bool isCurrentlySaved}) async {
    try {
      // Ensure we have a valid user ID
      if (userId.isEmpty) {
        return {'success': false, 'message': 'User ID cannot be empty'};
      }
      
      final action = isCurrentlySaved ? 'unsave' : 'save';
      final success = await _apiService.saveUser(userId, action);
      
      if (success) {
        if (isCurrentlySaved) {
          // Remove from saved users
          _savedUsers.removeWhere((user) => user.id.toString() == userId.toString());
        } else {
          // Refresh saved users list
          await fetchSavedUsers();
        }
        
        notifyListeners();
        return {'success': true};
      }
      
      // If we get here, the operation failed
      final errorMsg = 'Failed to $action user';
      _error = errorMsg;
      notifyListeners();
      return {'success': false, 'message': errorMsg};
      
    } catch (e, stackTrace) {
      final errorMsg = 'Error: ${e.toString()}';
      developer.log('Error toggling save user', error: e, stackTrace: stackTrace);
      
      _error = errorMsg;
      notifyListeners();
      return {'success': false, 'message': errorMsg};
    }
  }
}
