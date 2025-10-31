import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:fuetime_app/models/review.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ReviewProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  bool _isLoading = false;
  String? _errorMessage;
  List<Review> _reviews = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<Review> get reviews => _reviews;

  // Fetch reviews for a specific user
  Future<void> fetchReviews(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      print('Fetching reviews for user ID: $userId');
      // Use the existing getUserReviews method from ApiService
      final reviewsData = await _apiService.getUserReviews(userId);
      print('Raw reviews data received: $reviewsData');
      _reviews = reviewsData.map((json) {
        print('Processing review JSON: $json');
        final review = Review.fromJson(json);
        print('Parsed review - Name: ${review.reviewerName}, ID: ${review.reviewerId}, Photo: ${review.reviewerPhotoUrl}');
        return review;
      }).toList();
      print('Parsed ${_reviews.length} reviews successfully');
    } catch (e) {
      print('Error fetching reviews: $e');
      _errorMessage = 'Error fetching reviews: $e';
      _reviews = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Submit a new review
  Future<bool> submitReview({
    required String targetUserId,
    required double rating,
    required String comment,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Create a new review submission method
      final success = await _submitReviewToApi(
        targetUserId: targetUserId,
        rating: rating,
        comment: comment,
      );

      if (success) {
        // Add a small delay to ensure backend has processed the review
        await Future.delayed(const Duration(milliseconds: 500));
        // Refresh the reviews list after successful submission
        await fetchReviews(targetUserId);
        print('Reviews refreshed after submission. Total reviews: ${_reviews.length}');
        return true;
      } else {
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error submitting review: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Helper method to submit review to API
  Future<bool> _submitReviewToApi({
    required String targetUserId,
    required double rating,
    required String comment,
  }) async {
    try {
      final client = http.Client();
      final headers = await _getAuthHeaders();
      
      final payload = {
        'user_id': int.parse(targetUserId),
        'rating': rating.toInt(),
        'comment': comment,
      };
      
      print('Sending review payload: $payload');
      
      final response = await client.post(
        Uri.parse('${ApiService.baseUrl}/api/v1/reviews'),
        headers: headers,
        body: jsonEncode(payload),
      );

      print('Review submission response: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);
        return responseData['status'] == 'success' || response.statusCode == 201;
      } else {
        final responseData = jsonDecode(response.body);
        if (response.statusCode == 403) {
          _errorMessage = responseData['message'] ?? 'You can only review users you have had contact with';
        } else if (response.statusCode == 400) {
          _errorMessage = responseData['message'] ?? responseData['details'] ?? 'Invalid review data';
        } else if (response.statusCode == 422) {
          // Handle validation errors
          final errors = responseData['errors'] ?? responseData['message'];
          _errorMessage = errors is Map 
              ? errors.entries.map((e) => '${e.key}: ${e.value}').join('\n')
              : 'Validation error: ${responseData['message'] ?? 'Invalid data'}';
        } else {
          _errorMessage = responseData['message'] ?? 'Failed to submit review. Status: ${response.statusCode}';
        }
        return false;
      }
    } catch (e) {
      _errorMessage = 'Network error: $e';
      return false;
    }
  }

  // Helper method to get auth headers
  Future<Map<String, String>> _getAuthHeaders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };
    } catch (e) {
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
    }
  }

  // Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
