import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:fuetime_app/models/job_request.dart';
import 'package:fuetime_app/providers/job_request_provider.dart';
import 'package:fuetime_app/constants/app_colors.dart';
import 'package:fuetime_app/widgets/loading_indicator.dart';
import 'package:fuetime_app/widgets/empty_state_widget.dart';

class SentJobRequestsScreen extends StatefulWidget {
  const SentJobRequestsScreen({Key? key}) : super(key: key);

  @override
  _SentJobRequestsScreenState createState() => _SentJobRequestsScreenState();
}

class _SentJobRequestsScreenState extends State<SentJobRequestsScreen> {
  late Future<List<JobRequest>> _sentRequestsFuture;

  @override
  void initState() {
    super.initState();
    _loadSentRequests();
  }

  void _loadSentRequests() {
    setState(() {
      _sentRequestsFuture = Provider.of<JobRequestProvider>(context, listen: false)
          .getSentJobRequests(context);
    });
  }

  void _showRequestDetails(JobRequest request) {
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
                    const Icon(Icons.work_outline, size: 28, color: AppColors.primaryColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request.jobTitle ?? 'Untitled Job',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _getStatusColor(request.status).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(request.status),
                                    shape: BoxShape.circle,
                                  ),
                                  margin: const EdgeInsets.only(right: 6),
                                ),
                                Text(
                                  request.status.toString().split('.').last.toUpperCase(),
                                  style: TextStyle(
                                    color: _getStatusColor(request.status),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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

                // Request ID
                _buildDetailRow(Icons.confirmation_number, 'Request ID:', request.id),
                const SizedBox(height: 8),

                // Job ID
                _buildDetailRow(Icons.work, 'Job ID:', request.jobId),
                const SizedBox(height: 8),

                // Sent to
                _buildDetailRow(Icons.person, 'Sent to:', request.recipientName ?? 'Client'),
                const SizedBox(height: 8),

                _buildDetailRow(Icons.calendar_today, 'Sent on:',
                  DateFormat('MMM d, y • hh:mm a').format(request.createdAt)),
                const SizedBox(height: 8),

                // Last updated
                _buildDetailRow(Icons.update, 'Last updated:', _timeAgo(request.updatedAt)),
                const SizedBox(height: 8),

                // Message if available
                if (request.message?.isNotEmpty ?? false) ...[
                  _buildDetailRow(Icons.message, 'Your message:', request.message!, maxLines: 3),
                  const SizedBox(height: 8),
                ],

                // Rejection reason if available
                if (request.status == JobRequestStatus.rejected) ...[
                  _buildDetailRow(Icons.warning, 'Rejection reason:', 'Not provided', maxLines: 2),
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
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop(); // Close dialog first
                          _cancelRequest(request);
                        },
                        icon: const Icon(Icons.cancel, size: 18),
                        label: const Text('Cancel Request'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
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

  Future<void> _cancelRequest(JobRequest request) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request'),
        content: Text('Are you sure you want to cancel your request for "${request.jobTitle ?? 'this job'}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('NO'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('YES, CANCEL'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final provider = Provider.of<JobRequestProvider>(context, listen: false);
      await provider.updateRequestStatus(
        context: context,
        requestId: request.id,
        status: JobRequestStatus.cancelled,
      );
      _loadSentRequests(); // Refresh the list
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request cancelled successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'Failed to cancel request';

        // Check for specific error types
        if (e.toString().contains('403') || e.toString().toLowerCase().contains('forbidden')) {
          errorMessage = 'Authorization error: Unable to cancel this request. Please contact support if this issue persists.';
        } else if (e.toString().contains('404')) {
          errorMessage = 'Request not found. It may have already been cancelled or removed.';
        } else if (e.toString().toLowerCase().contains('network') || e.toString().toLowerCase().contains('socket')) {
          errorMessage = 'Network error. Please check your connection and try again.';
        } else {
          errorMessage = 'Failed to cancel request: ${e.toString()}';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'RETRY',
              textColor: Colors.white,
              onPressed: () => _cancelRequest(request),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Sent Requests'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        elevation: 0,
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
      body: FutureBuilder<List<JobRequest>>(
        future: _sentRequestsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LoadingIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: EmptyStateWidget(
                message: 'Error: ${snapshot.error}',
                icon: Icons.error_outline,
                onRetry: _loadSentRequests,
              ),
            );
          }
          final requests = snapshot.data ?? [];
          if (requests.isEmpty) {
            return Center(
              child: EmptyStateWidget(
                message: 'You have not sent any job requests yet.',
                icon: Icons.outgoing_mail,
                onRetry: _loadSentRequests,
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _loadSentRequests(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: requests.length,
              itemBuilder: (context, index) {
                final request = requests[index];
                return _buildRequestCard(request);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildRequestCard(JobRequest request) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16.0),
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showRequestDetails(request),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with job title and status
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _getStatusColor(request.status).withOpacity(0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.work_outline, size: 24, color: AppColors.primaryColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          request.jobTitle ?? 'Untitled Job',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        _buildStatusChip(request.status),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            // Job details
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sent to and Date row
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailRow(
                          Icons.person_outline,
                          'Sent to:',
                          request.recipientName ?? 'Client',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildDetailRow(
                          Icons.calendar_today,
                          'Sent on:',
                          DateFormat('MMM d, y • hh:mm a').format(request.createdAt),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 12),
                  
                  // Request message
                  if (request.message?.isNotEmpty ?? false) ...[
                    _buildDetailRow(
                      Icons.message_outlined,
                      'Your message:',
                      request.message!,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 8),
                  ],
                  
                  // Last updated
                  _buildDetailRow(
                    Icons.update,
                    'Last updated:',
                    '${_timeAgo(request.updatedAt)}',
                  ),
                ],
              ),
            ),
            
            // Actions
            if (request.status == JobRequestStatus.pending) ...[
              const Divider(height: 1, thickness: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _cancelRequest(request),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Cancel Request'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(JobRequestStatus status) {
    final statusText = status.toString().split('.').last;
    final statusColor = _getStatusColor(status);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
            margin: const EdgeInsets.only(right: 6),
          ),
          Text(
            statusText[0].toUpperCase() + statusText.substring(1),
            style: TextStyle(
              color: statusColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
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
  
  String _timeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays > 30) {
      return DateFormat('MMM d, y').format(date);
    } else if (difference.inDays > 1) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inHours > 1) {
      return '${difference.inHours} hours ago';
    } else if (difference.inMinutes > 1) {
      return '${difference.inMinutes} minutes ago';
    } else {
      return 'Just now';
    }
  }

  Color _getStatusColor(JobRequestStatus status) {
    switch (status) {
      case JobRequestStatus.pending:
        return const Color(0xFFFFA000); // Amber
      case JobRequestStatus.accepted:
        return const Color(0xFF4CAF50); // Green
      case JobRequestStatus.rejected:
        return const Color(0xFFF44336); // Red
      case JobRequestStatus.cancelled:
        return const Color(0xFF9E9E9E); // Grey
    }
  }
}
