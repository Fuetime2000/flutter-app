import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../models/job_posting.dart';
import '../../models/job_request.dart';
import '../../constants/app_colors.dart';
import '../../providers/job_request_provider.dart';
import '../../providers/auth_provider.dart';
import 'sent_job_requests_screen.dart';
class JobDetailScreen extends StatefulWidget {
  final JobPosting job;
  const JobDetailScreen({super.key, required this.job});
  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> with TickerProviderStateMixin {
  late JobPosting job;
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  int _currentImageIndex = 0;
  String _formatStatus(String status) {
    if (status == 'open') return 'open';
    return status.split('_').map((s) => '${s[0].toUpperCase()}${s.substring(1)}').join(' ');
  }

  String _formatCategory(String category) {
    return category.split('_').map((s) => '${s[0].toUpperCase()}${s.substring(1)}').join(' ');
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'open':
        return Colors.green;
      case 'in_progress':
        return Colors.blue;
      case 'completed':
        return Colors.grey;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _timeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    final dateFormat = DateFormat('MMM d, y');
    final timeFormat = DateFormat('h:mm a');

    // If the date is today, show time
    if (now.difference(date).inDays == 0) {
      return 'Today at ${timeFormat.format(date)}';
    }
    // If the date is yesterday
    else if (now.difference(date).inDays == 1) {
      return 'Yesterday at ${timeFormat.format(date)}';
    }
    // If within the last 7 days, show day name and time
    else if (difference.inDays < 7) {
      return '${DateFormat('EEEE').format(date)} at ${timeFormat.format(date)}';
    }
    // Otherwise show full date and time
    else {
      return '${dateFormat.format(date)} at ${timeFormat.format(date)}';
    }
  }

  String _maskEmail(String email) {
    if (email.isEmpty) return '';
    final parts = email.split('@');
    if (parts.length != 2) return email;
    
    final localPart = parts[0];
    final domainPart = parts[1];
    
    if (localPart.length <= 3) {
      return '${localPart[0]}***@${domainPart[0]}***.${domainPart.split('.').last}';
    }
    
    return '${localPart.substring(0, 2)}***${localPart[localPart.length - 1]}@${domainPart[0]}***.${domainPart.split('.').last}';
  }

  String _maskPhone(String phone) {
    if (phone.isEmpty) return '';
    // Remove all non-digits
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length <= 4) return '****';
    
    return '****${digits.substring(digits.length - 4)}';
  }

  Widget _buildRequestStatus(String text, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _requestJob(JobRequestProvider requestProvider) async {
    try {
      // Get AuthProvider instance
      final authProvider = Provider.of<AuthProvider>(context, listen: false);

      // Check if user is logged in
      if (!authProvider.isAuthenticated) {
        if (mounted) {
          // Show a more informative message and navigate to login
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please log in to request this job'),
              duration: Duration(seconds: 2),
            ),
          );

          // Navigate to login screen after a short delay
          await Future.delayed(const Duration(milliseconds: 500));
          if (mounted) {
            // Using GoRouter to navigate to login
            context.go('/login');
          }
        }
        return;
      }

      final userId = authProvider.userInfo?['id']?.toString() ?? '';

      if (userId.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to get user information. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Check if user is trying to request their own job
      if (userId == job.clientId) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You cannot request your own job'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Create a new job request
      final request = JobRequest(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        jobId: job.id,
        workerId: userId,
        clientId: job.clientId,
        status: JobRequestStatus.pending,
        message: 'I would like to work on this job',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Update the job with the new request
      if (mounted) {
        setState(() {
          job = job.copyWith(currentRequest: () => request);
        });
      }

      // Save the request to the provider with retry mechanism
      await _requestJobWithRetry(requestProvider, context, userId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Job request sent successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _handleRequestError(e);
      }
    }
  }

  Future<void> _requestJobWithRetry(JobRequestProvider requestProvider, BuildContext context, String userId) async {
    int retryCount = 0;
    const maxRetries = 2;

    while (retryCount <= maxRetries) {
      try {
        await requestProvider.requestJob(
          context: context,
          jobId: job.id,
          clientId: job.clientId,
          message: 'I would like to work on this job',
        );
        return; // Success, exit retry loop
      } catch (e) {
        retryCount++;
        if (retryCount <= maxRetries) {
          // Wait before retrying (exponential backoff)
          await Future.delayed(Duration(milliseconds: 500 * retryCount));
        } else {
          // Max retries reached, throw the error
          rethrow;
        }
      }
    }
  }

  void _handleRequestError(dynamic error) {
    String errorMessage = 'Failed to request job';
    Color backgroundColor = Colors.red;

    if (error.toString().contains('network') || error.toString().contains('timeout')) {
      errorMessage = 'Network error. Please check your connection and try again.';
    } else if (error.toString().contains('unauthorized') || error.toString().contains('forbidden')) {
      errorMessage = 'You are not authorized to request this job.';
      backgroundColor = Colors.orange;
    } else if (error.toString().contains('already exists') || error.toString().contains('duplicate')) {
      errorMessage = 'You have already requested this job.';
      backgroundColor = Colors.orange;
    } else {
      errorMessage = 'Failed to request job: ${error.toString()}';
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(errorMessage),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 4),
        action: error.toString().contains('network') || error.toString().contains('timeout')
          ? SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () => _requestJob(Provider.of<JobRequestProvider>(context, listen: false)),
            )
          : null,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    job = widget.job;
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOut,
    ));
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          // App Bar with Image
          _buildSliverAppBar(),

          // Content
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title and Status Section
                    _buildTitleSection(),

                    // Budget Section
                    _buildBudgetSection(),

                    // Description Section
                    _buildDescriptionSection(),

                    // Skills Section
                    if (widget.job.skillsRequired.isNotEmpty)
                      _buildSkillsSection(),

                    // Location Section
                    _buildLocationSection(),

                    // Duration Section
                    if (widget.job.duration != null)
                      _buildDurationSection(),

                    // Contact Section
                    _buildContactSection(),

                    // Posted Time Section
                    _buildPostedTimeSection(),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildSliverAppBar() {
    final hasImages = widget.job.images != null && 
                      widget.job.images!.isNotEmpty && 
                      !widget.job.images![0].contains('placeholder');

    return SliverAppBar(
      expandedHeight: hasImages ? 300 : 120,
      pinned: true,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        background: hasImages
            ? Stack(
                children: [
                  // Image Gallery
                  PageView.builder(
                    itemCount: widget.job.images!.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentImageIndex = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      return Image.network(
                        widget.job.images![index],
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primaryColor.withOpacity(0.3),
                                  AppColors.primaryLight.withOpacity(0.1),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.image_not_supported_outlined,
                                size: 64,
                                color: Colors.white,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  // Gradient Overlay
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.7),
                        ],
                      ),
                    ),
                  ),
                  // Image Counter
                  if (widget.job.images!.length > 1)
                    Positioned(
                      bottom: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.image, size: 16, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              '${_currentImageIndex + 1}/${widget.job.images!.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              )
            : Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primaryColor, AppColors.primaryLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTitleSection() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.job.title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(widget.job.status).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _getStatusColor(widget.job.status).withOpacity(0.4),
                  ),
                ),
                child: Text(
                  _formatStatus(widget.job.status),
                  style: TextStyle(
                    color: _getStatusColor(widget.job.status),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.category,
                  size: 16,
                  color: AppColors.primaryColor,
                ),
                const SizedBox(width: 6),
                Text(
                  _formatCategory(widget.job.category),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryColor.withOpacity(0.1),
            AppColors.primaryLight.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryColor.withOpacity(0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryColor.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.payments,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Budget',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.job.budgetWithType,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionSection() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.description,
                  color: AppColors.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Description',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.job.description,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkillsSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.star_outline,
                  color: AppColors.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Required Skills',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.job.skillsRequired.map((skill) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryColor, AppColors.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryColor.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  skill,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationSection() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.location_on,
                  color: AppColors.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Location',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.job.location,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          if (widget.job.address != null && widget.job.address!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              widget.job.address!,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDurationSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.schedule,
              color: AppColors.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Duration',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.job.duration!,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildContactSection() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.contact_phone,
                  color: AppColors.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Contact Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.job.contactEmail != null && widget.job.contactEmail!.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.email, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                    widget.job.contactEmail != null && widget.job.contactEmail!.isNotEmpty
                      ? Text(
                          _maskEmail(widget.job.contactEmail!),
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          ),
                        )
                      : const Text(
                          'Email not available',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          ),
                        ),
              ],
            ),
          ],
          if (widget.job.contactPhone != null && widget.job.contactPhone!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.phone, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                    widget.job.contactPhone != null && widget.job.contactPhone!.isNotEmpty
                      ? Text(
                          _maskPhone(widget.job.contactPhone!),
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          ),
                        )
                      : const Text(
                          'Phone not available',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          ),
                        ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPostedTimeSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.access_time,
            size: 16,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Text(
            'Posted ${_timeAgo(widget.job.createdAt)}',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBarContent(JobRequestProvider requestProvider) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.userInfo?['id']?.toString() ?? '';
    final jobClientId = widget.job.clientId ?? '';
    final isOwner = currentUserId.isNotEmpty && currentUserId == jobClientId;
    final currentRequest = widget.job.currentRequest;
    final isAuthenticated = authProvider.isAuthenticated;

    // Debug logging
    debugPrint('=== Job Detail Debug ===');
    debugPrint('Current User ID: "$currentUserId"');
    debugPrint('Job Client ID: "$jobClientId"');
    debugPrint('Is Owner: $isOwner');
    debugPrint('Is Authenticated: $isAuthenticated');
    debugPrint('Current Request: ${currentRequest?.status ?? 'none'}');
    debugPrint('User Info exists: ${authProvider.userInfo != null}');
    debugPrint('Job Client ID exists: ${jobClientId.isNotEmpty}');
    debugPrint('=======================');

    // If user info is not available yet, show loading or default to worker view
    if (authProvider.userInfo == null && !isAuthenticated) {
      debugPrint('Auth state not ready - showing login prompt as fallback');
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.login,
              size: 48,
              color: Colors.grey,
            ),
            SizedBox(height: 12),
            Text(
              'Please log in to request this job',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12),
            CircularProgressIndicator(),
          ],
        ),
      );
    }

    // If job data is incomplete or user info is unclear, default to worker view
    if (jobClientId.isEmpty || currentUserId.isEmpty) {
      debugPrint('Job data or user data incomplete - defaulting to worker view');
      return _buildWorkerActions(requestProvider, currentRequest);
    }

    if (isOwner) {
      debugPrint('Showing owner actions (no request button)');
      return _buildOwnerActions(requestProvider, currentRequest);
    } else {
      debugPrint('Showing worker actions (request button should appear)');
      return _buildWorkerActions(requestProvider, currentRequest);
    }
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Consumer<JobRequestProvider>(
          builder: (context, requestProvider, _) {
            // Sync job state with provider data
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _syncJobStateWithProvider(requestProvider);
            });

            return _buildBottomBarContent(requestProvider);
          },
        ),
      ),
    );
  }

  void _syncJobStateWithProvider(JobRequestProvider requestProvider) {
    // This method ensures that the local job state is synchronized
    // with the provider state to maintain consistency
    try {
      // For demo purposes, since the provider uses in-memory storage,
      // we'll rely on the local state management and let the provider
      // handle the persistence. The main goal is to ensure UI consistency.

      // In a real implementation with backend persistence, you would:
      // 1. Fetch the latest request status from the backend
      // 2. Update local state if it differs from provider state
      // 3. Use streams or periodic updates to keep data fresh

      // For now, we'll just ensure that if a request was successfully
      // saved to the provider, we update our local state accordingly
      if (job.currentRequest != null) {
        // The request is already in sync with the provider
        // since we update both simultaneously in _requestJob
      }
    } catch (e) {
      // Silently handle sync errors to avoid disrupting UI
      debugPrint('Error syncing job state: $e');
    }
  }

  Widget _buildRequestButton(JobRequestProvider requestProvider) {
    return ElevatedButton(
      onPressed: () => _requestJob(requestProvider),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 2,
      ),
      child: const Text(
        'Request This Job',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Future<void> _updateRequestStatus(
    JobRequestProvider requestProvider,
    JobRequest request,
    JobRequestStatus status,
  ) async {
    try {
      await requestProvider.updateRequestStatus(
        context: context,
        requestId: request.id,
        status: status,
      );

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == JobRequestStatus.accepted
                  ? 'Request accepted!'
                  : 'Request rejected!',
            ),
            backgroundColor: status == JobRequestStatus.accepted
                ? Colors.green
                : status == JobRequestStatus.rejected
                    ? Colors.orange
                    : Colors.grey,
          ),
        );

        // Update the current request in the job
        if (mounted) {
          setState(() {
            job = job.copyWith(
              currentRequest: () => request.copyWith(
                status: status,
                updatedAt: DateTime.now(),
              ),
            );
          });
        }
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

  Widget _buildOwnerActions(JobRequestProvider requestProvider, JobRequest? currentRequest) {
    if (currentRequest == null) {
      // Job owners cannot request their own jobs
      return const SizedBox.shrink();
    }

    // Check if the current user is the one who made the request
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.userInfo?['id']?.toString() ?? '';
    final isCurrentUserRequest = currentRequest?.workerId == currentUserId;

    if (!isCurrentUserRequest) {
      // Job owners cannot request their own jobs
      return const SizedBox.shrink();
    }

    switch (currentRequest.status) {
      case JobRequestStatus.pending:
        return Column(
          children: [
            _buildRequestStatus(
              'Request Pending',
              Icons.pending_actions,
              Colors.orange,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _updateRequestStatus(
                requestProvider,
                currentRequest,
                JobRequestStatus.cancelled,
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                side: BorderSide(color: Colors.grey.shade400),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Cancel Request',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      case JobRequestStatus.accepted:
        return _buildRequestStatus(
          'Request Accepted!',
          Icons.check_circle,
          Colors.green,
        );
      case JobRequestStatus.rejected:
        return _buildRequestStatus(
          'Request Rejected',
          Icons.cancel,
          Colors.red,
        );
      case JobRequestStatus.cancelled:
        return Column(
          children: [
            _buildRequestStatus(
              'Request Cancelled',
              Icons.cancel_outlined,
              Colors.grey,
            ),
            const SizedBox(height: 12),
            _buildRequestButton(requestProvider),
          ],
        );
    }
  }

  Widget _buildWorkerActions(
    JobRequestProvider requestProvider,
    JobRequest? currentRequest,
  ) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final isAuthenticated = authProvider.isAuthenticated;

    // If user is not authenticated, show login prompt
    if (!isAuthenticated) {
      debugPrint('User not authenticated - showing login prompt');
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.login,
              size: 48,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            const Text(
              'Please log in to request this job',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                // Navigate to login screen
                context.go('/login');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Log In',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // If no current request exists, show the request button
    if (currentRequest == null) {
      debugPrint('No current request - showing request button');
      return _buildRequestButton(requestProvider);
    }

    // Check if the current user is the one who made the request
    final currentUserId = authProvider.userInfo?['id']?.toString() ?? '';
    final isCurrentUserRequest = currentRequest.workerId == currentUserId;

    debugPrint('Current request exists - Worker ID: ${currentRequest.workerId}, Current User ID: $currentUserId, Is current user request: $isCurrentUserRequest');

    if (!isCurrentUserRequest) {
      debugPrint('Request exists but not by current user - showing request button');
      return _buildRequestButton(requestProvider);
    }

    debugPrint('Current user made the request - showing status: ${currentRequest.status}');

    switch (currentRequest.status) {
      case JobRequestStatus.pending:
        return Column(
          children: [
            _buildRequestStatus(
              'Request Pending',
              Icons.pending_actions,
              Colors.orange,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _updateRequestStatus(
                requestProvider,
                currentRequest,
                JobRequestStatus.cancelled,
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                side: BorderSide(color: Colors.grey.shade400),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Cancel Request',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      case JobRequestStatus.accepted:
        return _buildRequestStatus(
          'Request Accepted!',
          Icons.check_circle,
          Colors.green,
        );
      case JobRequestStatus.rejected:
        return _buildRequestStatus(
          'Request Rejected',
          Icons.cancel,
          Colors.red,
        );
      case JobRequestStatus.cancelled:
        return Column(
          children: [
            _buildRequestStatus(
              'Request Cancelled',
              Icons.cancel_outlined,
              Colors.grey,
            ),
            const SizedBox(height: 12),
            _buildRequestButton(requestProvider),
          ],
        );
    }
  }
}
