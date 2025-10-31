import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../models/job_request.dart';
import '../../providers/job_request_provider.dart';
import '../../constants/app_colors.dart';
import '../../widgets/loading_indicator.dart';
import '../../widgets/error_display.dart';
import 'sent_job_requests_screen.dart';

class JobRequestsScreen extends StatefulWidget {
  const JobRequestsScreen({super.key});

  @override
  State<JobRequestsScreen> createState() => _JobRequestsScreenState();
}

class _JobRequestsScreenState extends State<JobRequestsScreen> {
  @override
  void initState() {
    super.initState();
    // Load requests when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRequests();
    });
  }

  Future<void> _loadRequests() async {
    final requestProvider = context.read<JobRequestProvider>();
    // This will trigger the stream to load requests
    requestProvider.getRequestsForMyJobs(context);
  }

  String _formatStatus(JobRequestStatus status) {
    switch (status) {
      case JobRequestStatus.pending:
        return 'Pending';
      case JobRequestStatus.accepted:
        return 'Accepted';
      case JobRequestStatus.rejected:
        return 'Rejected';
      case JobRequestStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color _getStatusColor(JobRequestStatus status) {
    switch (status) {
      case JobRequestStatus.pending:
        return Colors.orange;
      case JobRequestStatus.accepted:
        return Colors.green;
      case JobRequestStatus.rejected:
        return Colors.red;
      case JobRequestStatus.cancelled:
        return Colors.grey;
    }
  }

  Future<void> _handleRequestAction(JobRequest request, JobRequestStatus action) async {
    final requestProvider = context.read<JobRequestProvider>();

    try {
      await requestProvider.updateRequestStatus(
        context: context,
        requestId: request.id,
        status: action,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == JobRequestStatus.accepted
                  ? 'Request accepted!'
                  : 'Request rejected!',
            ),
            backgroundColor: action == JobRequestStatus.accepted
                ? Colors.green
                : Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update request: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<Map<String, dynamic>?> _getWorkerProfile(String workerId) async {
    try {
      // TODO: Replace with actual profile API call
      // For now, return enhanced mock data
      await Future.delayed(const Duration(milliseconds: 300)); // Simulate API delay
      return {
        'id': workerId,
        'full_name': 'John Smith', // This should come from API
        'name': 'John Smith',
        'location': 'Mumbai, India', // This should come from API
        'profile_photo': null, // This should come from API
        'rating': 4.5, // This should come from API
        'completed_jobs': 12, // This should come from API
      };
    } catch (e) {
      debugPrint('Error loading worker profile: $e');
      return null;
    }
  }

  void _showRequestDetails(JobRequest request, Map<String, dynamic>? workerProfile) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    // Worker avatar
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primaryColor.withOpacity(0.2),
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: workerProfile?['profile_photo'] != null &&
                                workerProfile!['profile_photo'].toString().isNotEmpty
                            ? Image.network(
                                workerProfile['profile_photo'].toString(),
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryColor.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.person,
                                      size: 30,
                                      color: AppColors.primaryColor,
                                    ),
                                  );
                                },
                              )
                            : Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.person,
                                  size: 30,
                                  color: AppColors.primaryColor,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            workerProfile?['full_name']?.toString() ??
                                workerProfile?['name']?.toString() ??
                                'Unknown Worker',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            workerProfile?['location']?.toString() ?? 'Location not available',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (workerProfile?['rating'] != null) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(Icons.star, size: 16, color: Colors.amber),
                                Text(
                                  ' ${workerProfile!['rating']} • ${workerProfile['completed_jobs']} jobs',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(request.status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _formatStatus(request.status),
                        style: TextStyle(
                          color: _getStatusColor(request.status),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Details
                const Text(
                  'Request Details',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),

                // Job title
                _buildDetailRow(Icons.work, 'Applied for:', request.jobTitle ?? 'Untitled Job'),
                const SizedBox(height: 8),

                // Request ID
                _buildDetailRow(Icons.confirmation_number, 'Request ID:', request.id),
                const SizedBox(height: 8),

                // Date requested
                _buildDetailRow(Icons.calendar_today, 'Requested:',
                  DateFormat('MMM d, y • hh:mm a').format(request.createdAt)),
                const SizedBox(height: 8),

                // Last updated
                _buildDetailRow(Icons.update, 'Last updated:', _timeAgo(request.updatedAt)),
                const SizedBox(height: 8),

                // Message if available
                if (request.message?.isNotEmpty ?? false) ...[
                  _buildDetailRow(Icons.message, 'Message:', request.message!, maxLines: 3),
                  const SizedBox(height: 8),
                ],

                // Rejection reason if available
                if (request.status == JobRequestStatus.rejected) ...[
                  _buildDetailRow(Icons.warning, 'Rejection reason:', 'Request was declined', maxLines: 2),
                  const SizedBox(height: 16),
                ],

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('CLOSE'),
                    ),
                    if (request.status == JobRequestStatus.pending) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop(); // Close dialog first
                          _handleRequestAction(request, JobRequestStatus.rejected);
                        },
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Reject'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop(); // Close dialog first
                          _handleRequestAction(request, JobRequestStatus.accepted);
                        },
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Accept'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value, {int maxLines = 1}) {
    return Row(
      crossAxisAlignment: maxLines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 16, color: Colors.grey[500]),
        const SizedBox(width: 8),
        Text(
          '$title ',
          style: TextStyle(
            color: Colors.grey[700],
            fontSize: 13,
            height: 1.4,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
              height: 1.4,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildRequestCard(JobRequest request, Map<String, dynamic>? workerProfile) {
    return InkWell(
      onTap: () => _showRequestDetails(request, workerProfile),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Worker info row
              Row(
                children: [
                  // Worker avatar
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryColor.withOpacity(0.2),
                        width: 2,
                      ),
                    ),
                    child: ClipOval(
                      child: workerProfile?['profile_photo'] != null &&
                              workerProfile!['profile_photo'].toString().isNotEmpty
                          ? Image.network(
                              workerProfile['profile_photo'].toString(),
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryColor.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.person,
                                    size: 25,
                                    color: AppColors.primaryColor,
                                  ),
                                );
                              },
                            )
                          : Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: AppColors.primaryColor.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person,
                                size: 25,
                                color: AppColors.primaryColor,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Worker details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          workerProfile?['full_name']?.toString() ??
                              workerProfile?['name']?.toString() ??
                              'Unknown User',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          workerProfile?['location']?.toString() ?? 'Location not available',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _getStatusColor(request.status).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _getStatusColor(request.status).withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      _formatStatus(request.status),
                      style: TextStyle(
                        color: _getStatusColor(request.status),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Job title and request message
              Text(
                'Applied for: ${request.jobTitle ?? 'Job'}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),

              if (request.message != null && request.message!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '"${request.message}"',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Request date
              Row(
                children: [
                  Icon(Icons.access_time, size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    'Requested ${_timeAgo(request.createdAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),

              // Action buttons for pending requests
              if (request.status == JobRequestStatus.pending) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _handleRequestAction(request, JobRequestStatus.rejected),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Reject',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _handleRequestAction(request, JobRequestStatus.accepted),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Accept',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _timeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        return '${difference.inMinutes}m ago';
      }
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return DateFormat('MMM d').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Job Requests',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.send, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SentJobRequestsScreen(),
                ),
              );
            },
            tooltip: 'View Sent Requests',
          ),
        ],
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryColor, AppColors.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: Consumer<JobRequestProvider>(
        builder: (context, requestProvider, _) {
          return StreamBuilder<List<JobRequest>>(
            stream: requestProvider.getRequestsForMyJobs(context),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: LoadingIndicator());
              }

              if (snapshot.hasError) {
                return ErrorDisplay(
                  message: 'Failed to load job requests: ${snapshot.error}',
                  onRetry: _loadRequests,
                );
              }

              final requests = snapshot.data ?? [];

              if (requests.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.inbox_outlined,
                        size: 64,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No job requests yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'When users request your jobs, they\'ll appear here',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: requests.length,
                itemBuilder: (context, index) {
                  final request = requests[index];
                  return FutureBuilder<Map<String, dynamic>?>(
                    future: _getWorkerProfile(request.workerId),
                    builder: (context, profileSnapshot) {
                      final workerProfile = profileSnapshot.data;
                      return _buildRequestCard(request, workerProfile);
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

    }

  Future<Map<String, dynamic>?> _getWorkerProfile(String workerId) async {
    
  }