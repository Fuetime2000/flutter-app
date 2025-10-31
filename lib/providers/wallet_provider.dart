import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:fuetime_app/models/transaction.dart';
import 'package:fuetime_app/services/api_service.dart';

class WalletProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  double _balance = 0.0;
  List<Transaction> _transactions = [];
  bool _isLoading = false;
  String? _error;
  
  // Getters
  double get balance => _balance;
  List<Transaction> get transactions => _transactions;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  // Update the wallet balance
  void updateBalance(double newBalance) {
    _balance = newBalance;
    notifyListeners();
  }
  
  // Fetch wallet info
  Future<void> fetchWalletInfo({bool refresh = false}) async {
    if (_isLoading && !refresh) return;
    
    try {
      _isLoading = true;
      _error = null;
      if (refresh) {
        notifyListeners();
      }
      
      final response = await _apiService.getWalletInfo();
      
      // Debug log the raw response
      log('Wallet API Response: ${jsonEncode(response)}');
      
      // Update balance
      final newBalance = (response['balance'] ?? response['data']?['balance'] ?? 0).toDouble();
      log('Updating wallet balance from $_balance to $newBalance');
      _balance = newBalance;
      
      // Update transactions
      final transactionsData = response['transactions'] ?? response['data']?['transactions'] ?? [];
      if (transactionsData is List) {
        _transactions = transactionsData
            .where((txn) => txn != null)
            .map<Transaction>((txn) {
              // Log each transaction being processed
              log('Processing transaction: ${jsonEncode(txn)}');
              return Transaction.fromJson(txn);
            })
            .toList();
      }
      
      log('Updated transactions count: ${_transactions.length}');
      _error = null;
    } catch (e) {
      _error = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  // Add money to wallet
  Future<Map<String, dynamic>> addMoney(double amount, {String description = 'Wallet top-up'}) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();
      
      final response = await _apiService.addMoneyToWallet(amount, description);
      _balance = (response['balance'] ?? _balance).toDouble();
      
      // Refresh transactions after adding money
      await fetchWalletInfo(refresh: true);
      
      return response;
    } catch (e) {
      _error = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  // Create Razorpay order
  Future<Map<String, dynamic>> createWalletOrder(double amount) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();
      
      final response = await _apiService.createWalletOrder(amount);
      return response;
    } catch (e) {
      _error = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  // Clear error state
  void clearError() {
    _error = null;
    notifyListeners();
  }
  
  // Verify payment and add money to wallet
  Future<bool> verifyAndAddMoney({
    required String paymentId,
    required String orderId,
    required String signature,
    required double amount,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();
      
      log('Verifying payment with backend - PaymentId: $paymentId, OrderId: $orderId, Amount: $amount');
      
      // Call backend API to verify payment
      final response = await _apiService.verifyPayment(
        paymentId: paymentId,
        orderId: orderId,
        signature: signature,
        amount: amount,
      );
      
      log('Payment verification response: ${jsonEncode(response)}');
      
      if (response['success'] == true) {
        // Update local balance from response
        final newBalance = (response['balance'] ?? response['data']?['balance'] ?? _balance).toDouble();
        log('Updating balance from $_balance to $newBalance');
        
        // Force update the balance immediately
        _balance = newBalance;
        
        // Create a new transaction for the successful payment
        final newTransaction = Transaction(
          id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
          amount: amount,
          description: 'Wallet Top-up',
          date: DateTime.now(),
          status: 'completed',
          balanceAfter: newBalance,
        );
        
        // Add the new transaction to the beginning of the list
        _transactions.insert(0, newTransaction);
        
        // Force refresh transactions to sync with server
        await fetchWalletInfo(refresh: true);
        
        log('Payment verified successfully. New balance: $_balance');
        return true;
      } else {
        _error = response['message'] ?? 'Payment verification failed';
        log('Payment verification failed: $_error');
        return false;
      }
    } catch (e) {
      _error = e.toString();
      log('Error in verifyAndAddMoney: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
