import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/providers/wallet_provider.dart';

class CallProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  bool _isLoading = false;
  String? _error;
  Map<String, dynamic>? _currentCall;
  
  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  Map<String, dynamic>? get currentCall => _currentCall;
  
  // Clear error state
  void clearError() {
    _error = null;
    notifyListeners();
  }
  
  // Check wallet balance and deduct call charge
  Future<bool> checkAndDeductCallCharge(WalletProvider walletProvider) async {
    try {
      const double callCharge = 2.5; // Rs. 2.5 per call
      
      // Refresh wallet balance
      await walletProvider.fetchWalletInfo(refresh: true);
      
      // Safely get the current balance
      final currentBalance = walletProvider.balance;
      log('Current wallet balance: ₹$currentBalance');
      
      if (currentBalance < callCharge) {
        _error = 'Insufficient balance. You need ₹$callCharge to make a call.';
        log(_error!);
        notifyListeners();
        return false;
      }
      
      log('Attempting to deduct ₹$callCharge for call...');
      final deductResponse = await _apiService.deductCallCharge(callCharge);
      
      // Log the full response for debugging
      log('Deduct call charge response: $deductResponse');
      
      // Check if the response indicates success
      final isSuccess = deductResponse['success'] == true;
      
      if (isSuccess) {
        double newBalance = currentBalance - callCharge; // Default fallback
        bool balanceUpdated = false;
        
        // Try to get balance from different possible response formats
        final balanceValue = deductResponse['balance'];
        
        if (balanceValue != null) {
          try {
            // Handle different possible balance value types
            if (balanceValue is double) {
              newBalance = balanceValue;
              balanceUpdated = true;
            } else if (balanceValue is int) {
              newBalance = balanceValue.toDouble();
              balanceUpdated = true;
            } else if (balanceValue is String) {
              newBalance = double.tryParse(balanceValue) ?? newBalance;
              balanceUpdated = newBalance != (currentBalance - callCharge); // Only true if parsing was successful
            }
            log('Parsed new balance from response: ₹$newBalance');
          } catch (e) {
            log('Error parsing balance value: $e');
          }
        }
        
        // Update the wallet balance
        walletProvider.updateBalance(newBalance);
        log('Updated wallet balance to: ₹$newBalance');
        
        // If we couldn't parse the balance from response, refresh it
        if (!balanceUpdated) {
          log('Could not parse balance from response, refreshing wallet...');
          await walletProvider.fetchWalletInfo(refresh: true);
        }
        
        log('Successfully processed call charge');
        return true;
      } else {
        // Handle error response
        final errorMsg = (deductResponse['message'] ?? 
                         deductResponse['error']?.toString() ?? 
                         'Failed to deduct call charge').toString();
        _error = errorMsg;
        log('Deduction failed: $errorMsg');
        notifyListeners();
        return false;
      }
      
    } catch (e, stackTrace) {
      _error = 'Error processing call charge: ${e.toString()}';
      log('Error in checkAndDeductCallCharge: $e', error: e, stackTrace: stackTrace);
      notifyListeners();
      return false;
    }
  }
  
  // Initiate a call
  Future<bool> initiateCall({
    required String calleeId,
    required WalletProvider walletProvider,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();
      
      // First check and deduct wallet balance
      final chargeDeducted = await checkAndDeductCallCharge(walletProvider);
      if (!chargeDeducted) {
        return false; // Error message already set in checkAndDeductCallCharge
      }
      
      // Get current user ID from shared preferences
      final prefs = await SharedPreferences.getInstance();
      final currentUserId = prefs.getString('user_id');
      
      if (currentUserId == null) {
        _error = 'User not authenticated';
        notifyListeners();
        return false;
      }
      
      // Call the API to initiate the call
      try {
        // Ensure user IDs are in the correct format for the API
        // The API expects integers, but we'll let the ApiService handle the conversion
        // to ensure consistency with the server's expectations
        final response = await _apiService.handleCall({
          'caller_id': currentUserId,
          'callee_id': calleeId,
          'status': 'initiated',
        });
        
        if (response['status'] == 'success') {
          _currentCall = response['call'];
          log('Call initiated successfully: ${_currentCall?['call_id']}');
          return true;
        } else {
          _error = response['message'] ?? 'Failed to initiate call';
          notifyListeners();
          return false;
        }
      } catch (apiError) {
        // If call API fails, still allow the call to proceed
        // The wallet balance was already checked
        log('Call API unavailable, proceeding with direct call: $apiError');
        return true;
      }
    } catch (e) {
      _error = 'Error initiating call: ${e.toString()}';
      log('Error in initiateCall: $e');
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  // Update call status
  Future<bool> updateCallStatus({
    required String callId,
    required String status,
    int? duration,
    double? cost,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();
      
      final payload = {
        'call_id': callId,
        'status': status,
        if (duration != null) 'duration': duration,
        if (cost != null) 'cost': cost,
      };
      
      final response = await _apiService.handleCall(payload);
      
      if (response['status'] == 'success') {
        _currentCall = response['call'];
        log('Call status updated to: $status');
        return true;
      } else {
        _error = response['message'] ?? 'Failed to update call status';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'Error updating call status: ${e.toString()}';
      log('Error in updateCallStatus: $e');
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
