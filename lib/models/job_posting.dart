import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import 'job_request.dart';

class JobPosting {
  final String id;
  final String title;
  final String description;
  final String category;
  final double budget;
  final String budgetType; // 'fixed' or 'hourly'
  final String location;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? duration;
  final List<String> skillsRequired;
  final String? contactPhone;
  final String? contactEmail;
  final String clientId;
  final String clientName;
  final String? clientPhotoUrl;
  final String status; // 'open', 'in_progress', 'completed', 'cancelled'
  final JobRequest? currentRequest; // Current user's request for this job
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String>? images;

  JobPosting({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.budget,
    required this.budgetType,
    required this.location,
    this.address,
    this.latitude,
    this.longitude,
    this.duration,
    required this.skillsRequired,
    this.contactPhone,
    this.contactEmail,
    required this.clientId,
    this.clientName = '',
    this.clientPhotoUrl,
    required this.status,
    this.currentRequest,
    required this.createdAt,
    required this.updatedAt,
    this.images,
  });

  factory JobPosting.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse date fields
    DateTime _parseDate(dynamic dateValue) {
      if (dateValue is String) {
        return DateTime.tryParse(dateValue) ?? DateTime.now();
      }
      return DateTime.now();
    }

    // Safely parse skills_required
    List<String> _parseSkills(dynamic skills) {
      if (skills is List) {
        return skills.map((s) => s.toString()).toList();
      }
      if (skills is String) {
        return skills.split(',').map((s) => s.trim()).toList();
      }
      return [];
    }

    return JobPosting(
      id: json['id']?.toString() ?? '',
      title: json['title'] ?? 'No Title',
      description: json['description'] ?? 'No Description',
      category: json['category'] ?? 'General',
      budget: (json['budget'] as num?)?.toDouble() ?? 0.0,
      budgetType: json['budget_type'] ?? 'fixed',
      location: json['location'] ?? 'Unknown Location',
      address: json['address'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      duration: json['duration'] as String?,
      skillsRequired: _parseSkills(json['skills_required']),
      contactPhone: json['contact_phone'] as String?,
      contactEmail: json['contact_email'] as String?,
      clientId: json['client_id']?.toString() ?? '',
      clientName: json['client_name'] ?? 'Anonymous',
      clientPhotoUrl: json['client_photo_url'] as String?,
      status: json['status'] ?? 'open',
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      images: json['images'] is List
          ? List<String>.from(json['images'].map((i) => i.toString()))
          : [],
      currentRequest: json['current_request'] != null
          ? JobRequest.fromJson(json['current_request'])
          : null,
    );
  }

  /// Validates that all required fields are present and valid
  void validate() {
    if (title.trim().isEmpty) {
      throw ArgumentError('Title is required');
    }
    if (description.trim().isEmpty) {
      throw ArgumentError('Description is required');
    }
    if (category.trim().isEmpty) {
      throw ArgumentError('Category is required');
    }
    if (budget <= 0) {
      throw ArgumentError('Budget must be greater than 0');
    }
    if (location.trim().isEmpty) {
      throw ArgumentError('Location is required');
    }
    if (contactEmail?.trim().isEmpty ?? true) {
      throw ArgumentError('Contact email is required');
    }
  }

  Map<String, dynamic> toJson() {
    // Validate required fields
    validate();
    
    // Ensure all required fields are present and properly formatted
    final Map<String, dynamic> data = {
      'title': title.trim(),
      'description': description.trim(),
      'category': category.trim(),
      'budget': budget,
      'budget_type': budgetType,
      'location': location.trim(),
      'address': (address ?? location).trim(),
      'status': status,
      'skills_required': skillsRequired.isNotEmpty ? skillsRequired : ['General'],
      'contact_phone': (contactPhone ?? '').trim(),
      'contact_email': (contactEmail ?? '').trim().toLowerCase(),
    };
    
    if (latitude != null) data['latitude'] = latitude;
    if (longitude != null) data['longitude'] = longitude;
    if (duration != null && duration!.trim().isNotEmpty) {
      data['duration'] = duration!.trim();
    }
    
    return data;
  }

  // Format budget with Indian Rupee symbol and number formatting
  String get formattedBudget {
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    return formatter.format(budget);
  }

  // Get budget with type (e.g., "₹10,000 total" or "₹500/hr")
  String get budgetWithType {
    return budgetType == 'fixed' 
        ? '$formattedBudget total' 
        : '$formattedBudget/hr';
  }

  JobPosting copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    double? budget,
    String? budgetType,
    String? location,
    String? address,
    double? latitude,
    double? longitude,
    String? duration,
    List<String>? skillsRequired,
    String? contactPhone,
    String? contactEmail,
    String? clientId,
    String? clientName,
    String? clientPhotoUrl,
    String? status,
    ValueGetter<JobRequest?>? currentRequest,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? images,
  }) {
    return JobPosting(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      budget: budget ?? this.budget,
      budgetType: budgetType ?? this.budgetType,
      location: location ?? this.location,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      duration: duration ?? this.duration,
      skillsRequired: skillsRequired ?? this.skillsRequired,
      contactPhone: contactPhone ?? this.contactPhone,
      contactEmail: contactEmail ?? this.contactEmail,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      clientPhotoUrl: clientPhotoUrl ?? this.clientPhotoUrl,
      status: status ?? this.status,
      currentRequest: currentRequest != null ? currentRequest() : this.currentRequest,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      images: images ?? this.images,
    );
  }
}

class JobPostingProvider with ChangeNotifier {
  List<JobPosting> _jobPostings = [];
  bool _isLoading = false;
  String? _error;
  int _currentPage = 1;
  bool _hasMore = true;
  static const int _perPage = 10;

  List<JobPosting> get jobPostings => _jobPostings;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasMore => _hasMore;

  Future<void> loadJobPostings({bool refresh = false}) async {
    if (_isLoading) return;
    
    if (refresh) {
      _currentPage = 1;
      _hasMore = true;
      _jobPostings = [];
    } else if (!_hasMore) {
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final dynamic response = await ApiService().getJobPostings(
        page: _currentPage,
        perPage: _perPage,
        status: 'open',
      );

      // Debug log the response type and content
      debugPrint('Response type: ${response.runtimeType}');
      debugPrint('Response content: $response');

      List<dynamic> data = [];
      
      // Handle different response formats
      if (response is Map) {
        // Case 1: Response has 'data' field that's a list
        if (response['data'] is List) {
          data = List<dynamic>.from(response['data'] as List);
          debugPrint('Found ${data.length} jobs in response data');
        } 
        // Case 2: Response is a single job posting
        else if (response['id'] != null) {
          data = [response];
          debugPrint('Found single job in response');
        }
        // Case 3: Response is a map with job data directly
        else {
          // Try to extract job data from map values
          final potentialJobs = response.values.whereType<Map>().toList();
          if (potentialJobs.isNotEmpty) {
            data = potentialJobs;
            debugPrint('Extracted ${data.length} jobs from map values');
          } else {
            // If no jobs found in map values, try to use the entire response as a job
            data = [response];
            debugPrint('Using entire response as a single job');
          }
        }
        
        // Update pagination info if available
        if (response is Map) {
          final pagination = (response['pagination'] as Map?) ?? (response['meta'] as Map?) ?? {};
          _currentPage = (pagination['current_page'] ?? _currentPage + 1).toInt();
          _hasMore = pagination['has_next'] ?? (pagination['next_page_url'] != null) ?? false;
        } else {
          _currentPage++;
          _hasMore = false;
        }
      } 
      // Case 4: Response is a list
      else if (response is List) {
        data = List<dynamic>.from(response);
        debugPrint('Found ${data.length} jobs in direct list response');
        _currentPage++;
        _hasMore = false;
      }
      
      // Process the jobs
      final List<JobPosting> newJobs = [];
      for (var item in data) {
        try {
          if (item is Map<String, dynamic>) {
            newJobs.add(JobPosting.fromJson(item));
          }
        } catch (e) {
          debugPrint('Error parsing job item: $e');
          debugPrint('Problematic item: $item');
        }
      }
      
      if (refresh) {
        _jobPostings = [];
      }
      
      _jobPostings.addAll(newJobs);
      debugPrint('Successfully loaded ${newJobs.length} jobs. Total jobs: ${_jobPostings.length}');
      
    } catch (e, stackTrace) {
      _error = 'Failed to load job postings: ${e.toString()}';
      debugPrint('Error loading job postings: $e');
      debugPrint('Stack trace: $stackTrace');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<JobPosting?> createJobPosting(JobPosting jobPosting, {List<File>? images}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Validate the job posting before sending
      jobPosting.validate();
      
      // Prepare the job data with proper validation
      final jobData = jobPosting.toJson();
      
      // Log the data being sent for debugging
      debugPrint('Sending job posting data: $jobData');
      
      final response = await ApiService().createJobPosting(
        jobData,
        images: images,
      );
      
      if (response['status'] == 'success') {
        // Get the job data from the response
        final responseData = response['data'] ?? response;
        
        // Create a copy of the response data to modify
        final jobData = Map<String, dynamic>.from(responseData);
        
        debugPrint('📦 Full backend response: $response');
        debugPrint('📦 Response data keys: ${responseData.keys}');
        debugPrint('📦 Job data: $jobData');
        
        // If we have images but no image URLs in the response, handle it
        if (images != null && images.isNotEmpty) {
          // Check if images are in the response
          if (jobData['images'] == null || jobData['images'] is! List || (jobData['images'] as List).isEmpty) {
            debugPrint('⚠️ ============================================');
            debugPrint('⚠️ BACKEND IMAGE UPLOAD ISSUE DETECTED');
            debugPrint('⚠️ ============================================');
            debugPrint('⚠️ Uploaded ${images.length} image(s) but backend returned empty/null images');
            debugPrint('⚠️ Backend response images field: ${jobData['images']}');
            debugPrint('⚠️ ');
            debugPrint('⚠️ BACKEND LOGS SHOW:');
            debugPrint('⚠️ - Image saved: 424e31a7-7bb7-4b5d-b43a-4297c66c32c2.jpg');
            debugPrint('⚠️ - Total images saved: ${images.length}');
            debugPrint('⚠️ ');
            debugPrint('⚠️ BACKEND FIX NEEDED:');
            debugPrint('⚠️ Backend needs to include saved image URLs in response:');
            debugPrint('⚠️ Example response format:');
            debugPrint('⚠️ {');
            debugPrint('⚠️   "status": "success",');
            debugPrint('⚠️   "data": {');
            debugPrint('⚠️     "job": {');
            debugPrint('⚠️       "id": 12,');
            debugPrint('⚠️       "images": [');
            debugPrint('⚠️         "http://YOUR_SERVER/uploads/424e31a7-7bb7-4b5d-b43a-4297c66c32c2.jpg"');
            debugPrint('⚠️       ],');
            debugPrint('⚠️       ...other fields');
            debugPrint('⚠️     }');
            debugPrint('⚠️   }');
            debugPrint('⚠️ }');
            debugPrint('⚠️ ');
            debugPrint('⚠️ Backend should return the full URL path to saved images!');
            debugPrint('⚠️ ============================================');
            
            // Set to null so images section doesn't show
            jobData['images'] = null;
          } else {
            debugPrint('✅ Successfully received ${(jobData['images'] as List).length} image URL(s) from API');
            debugPrint('✅ Image URLs: ${jobData['images']}');
          }
        }
        
        // Create the job from the modified data
        final newJob = JobPosting.fromJson(jobData);
        
        // Add the new job to the beginning of the list
        _jobPostings.insert(0, newJob);
        notifyListeners();
        
        debugPrint('Successfully created job posting with ID: ${newJob.id}');
        if (images != null && images.isNotEmpty) {
          debugPrint('Job includes ${images.length} images');
        }
        
        return newJob;
      } else {
        // Extract error message from response
        final errorMessage = response['message'] ?? 
                           response['error'] ?? 
                           (response['errors'] is Map 
                             ? (response['errors'] as Map).values.join('\n')
                             : response['errors']?.toString()) ?? 
                           'Failed to create job posting';
        
        _error = errorMessage is String ? errorMessage : errorMessage.toString();
        debugPrint('API Error: $_error');
        return null;
      }
    } on ArgumentError catch (e) {
      // Handle validation errors
      _error = e.message;
      debugPrint('Validation Error: ${e.message}');
      return null;
    } catch (e, stackTrace) {
      _error = 'Failed to create job posting: ${e.toString()}';
      debugPrint('Error creating job posting: $e');
      debugPrint('Stack trace: $stackTrace');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
