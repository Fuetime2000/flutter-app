import 'package:provider/provider.dart';
import 'package:flutter/material.dart';
import 'package:fuetime_app/models/job_request.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/services/api_service.dart';

class JobRequestProvider with ChangeNotifier {
  // In-memory storage for demo purposes
  final List<JobRequest> _jobRequests = [];

  // Helper method to get current authenticated user from AuthProvider
  Map<String, dynamic>? _getCurrentUser(BuildContext context) {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.userInfo;
    } catch (e) {
      debugPrint('Error getting current user: $e');
      return null;
    }
  }

  String? _getCurrentUserId(BuildContext context) {
    final user = _getCurrentUser(context);
    return user?['id']?.toString();
  }

  bool _isAuthenticated(BuildContext context) {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.isAuthenticated;
    } catch (e) {
      debugPrint('Error checking authentication: $e');
      return false;
    }
  }

  // Helper method to get job title (for demo purposes)
  Future<String?> _getJobTitle(String jobId) async {
    // In a real implementation, this would fetch from the job provider or API
    // For demo purposes, return a placeholder
    return 'Job #$jobId';
  }

  // Check if user has already requested this job
  bool hasRequestedJob(String jobId, String userId) {
    return _jobRequests.any((request) => 
      request.jobId == jobId && 
      request.workerId == userId &&
      request.status != JobRequestStatus.rejected &&
      request.status != JobRequestStatus.cancelled
    );
  }

  // Get existing request for a job by the current user
  JobRequest? getExistingRequest(String jobId, String userId) {
    try {
      return _jobRequests.firstWhere(
        (request) => request.jobId == jobId && request.workerId == userId,
      );
    } catch (e) {
      return null;
    }
  }

  // Request a job
  Future<void> requestJob({
    required BuildContext context,
    required String jobId,
    required String clientId,
    String? message,
  }) async {
    try {
      // Check authentication using AuthProvider
      if (!_isAuthenticated(context)) {
        throw Exception('User not logged in');
      }

      final userId = _getCurrentUserId(context);
      if (userId == null || userId.isEmpty) {
        throw Exception('Unable to get user ID');
      }

      // Check for existing request
      final existingRequest = getExistingRequest(jobId, userId);
      if (existingRequest != null) {
        // If there's already a pending/accepted request, throw an error
        if (existingRequest.status == JobRequestStatus.pending || 
            existingRequest.status == JobRequestStatus.accepted) {
          throw Exception('You have already requested this job');
        }
        // If the previous request was rejected or cancelled, we'll allow creating a new one
      }

      // First create the request locally for immediate UI update
      final request = JobRequest(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        jobId: jobId,
        jobTitle: await _getJobTitle(jobId),
        workerId: userId,
        clientId: clientId,
        status: JobRequestStatus.pending,
        message: message ?? 'I would like to work on this job',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Add to local state first for immediate UI update
      _jobRequests.add(request);
      notifyListeners();
      debugPrint('Job request added locally: ${request.id}');

      try {
        // Make API call to save the request
        final apiService = ApiService();
        final response = await apiService.requestJob(
          jobId: jobId,
          clientId: clientId,
          workerId: userId,
          message: message,
        );

        // The API call was successful, now update the local request with the real data from the server.
        final serverRequestId = response['id']?.toString();
        if (serverRequestId != null) {
          final index = _jobRequests.indexWhere((r) => r.id == request.id);
          if (index != -1) {
            // Replace the temporary local request with the confirmed server data.
            _jobRequests[index] = JobRequest.fromJson(response);
            debugPrint('Local job request ${request.id} updated with server ID $serverRequestId.');
            notifyListeners();
          } else {
            // If the local request was somehow removed, add the new one from the server.
            _jobRequests.add(JobRequest.fromJson(response));
            notifyListeners();
          }
        } else {
          // If the server response doesn't contain an ID, something is wrong.
          throw Exception('Server did not return an ID for the job request.');
        }
        
        debugPrint('Job request saved to API successfully');
      } catch (apiError) {
        // If API call fails, remove the local request and rethrow the error
        _jobRequests.removeWhere((r) => r.id == request.id);
        notifyListeners();
        debugPrint('Failed to save job request to API: $apiError');
        rethrow;
      }
    } catch (e) {
      debugPrint('Error in requestJob: $e');
      rethrow;
    }
  }

  // Update request status (accept/reject/cancel)
  Future<void> updateRequestStatus({
    required BuildContext context,
    required String requestId,
    required JobRequestStatus status,
    String? rejectionReason,
  }) async {
    try {
      // Convert the status to the API format (e.g., 'accepted', 'rejected', 'cancelled')
      final statusString = status.toString().split('.').last.toLowerCase();
      
      // Call the API to update the status
      final apiService = ApiService();
      final response = await apiService.updateJobRequestStatus(
        requestId: requestId,
        status: statusString,
        rejectionReason: rejectionReason,
      );
      
      // The API call was successful, update the local state.
      final updatedRequestData = response['data'] ?? response;
      final index = _jobRequests.indexWhere((r) => r.id == requestId);

      if (index != -1) {
        // Update the existing request in the list with the new data from the server.
        _jobRequests[index] = JobRequest.fromJson(updatedRequestData);
        debugPrint('Updated job request $requestId to status $statusString.');
        notifyListeners();

        // Show success message
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Request ${statusString}d successfully.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        debugPrint('Could not find job request $requestId in local list to update.');
      }
    } catch (e) {
      debugPrint('Error updating request status: $e');
      
      // Show error message
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update request: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      rethrow;
    }
  }
  

  // Get all requests for a job
  Stream<List<JobRequest>> getJobRequests(String jobId) {
    return Stream.value(_jobRequests.where((r) => r.jobId == jobId).toList());
  }

  // Get current user's requests
  Stream<List<JobRequest>> getMyRequests(BuildContext context) {
    final userId = _getCurrentUserId(context);
    if (userId == null) return Stream.value([]);

    return Stream.value(
      _jobRequests
          .where((r) => r.workerId == userId)
          .toList()
          .reversed
          .toList(),
    );
  }

  // Get requests for current user's jobs
  Stream<List<JobRequest>> getRequestsForMyJobs(BuildContext context) {
    final userId = _getCurrentUserId(context);
    debugPrint('Getting job requests for user: $userId');
    
    if (userId == null) {
      debugPrint('No user ID found');
      return Stream.value([]);
    }

    // Filter requests where current user is the client
    final requests = _jobRequests.where((r) => r.clientId == userId).toList();
    debugPrint('Found ${requests.length} job requests for user $userId');
    
    // Sort by creation date, newest first
    requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    
    return Stream.value(requests);
  }

  // Get all job requests sent by the current user
  Future<List<JobRequest>> getSentJobRequests(BuildContext context) async {
    final userId = _getCurrentUserId(context);
    if (userId == null) return [];

    try {
      // Fetch sent job requests from the API
      final apiService = ApiService();
      final response = await apiService.getSentJobRequests();
      
      debugPrint('Fetched ${response.length} sent job requests from API');
      
      // Convert the response to JobRequest objects
      final sentRequests = response.map((data) => JobRequest.fromJson(data)).toList();
      
      // Update the local cache with the fetched requests
      for (final request in sentRequests) {
        final index = _jobRequests.indexWhere((r) => r.id == request.id);
        if (index != -1) {
          _jobRequests[index] = request;
        } else {
          _jobRequests.add(request);
        }
      }
      
      // Sort by creation date, newest first
      sentRequests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      
      return sentRequests;
    } catch (e) {
      debugPrint('Error fetching sent job requests from API: $e');
      
      // Fallback to local cache if API call fails
      final sentRequests = _jobRequests
          .where((r) => r.workerId == userId)
          .toList();
          
      // Sort by creation date, newest first
      sentRequests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      
      return sentRequests;
    }
  }
}
