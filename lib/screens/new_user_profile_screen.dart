import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/models/review.dart' as ReviewModel;
import 'package:fuetime_app/screens/chat/chat_detail_screen.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/providers/review_provider.dart';
import 'package:fuetime_app/providers/call_provider.dart';
import 'package:fuetime_app/providers/wallet_provider.dart';
import 'package:fuetime_app/widgets/insufficient_balance_dialog.dart';
import 'package:fuetime_app/screens/wallet/wallet_screen.dart';
import 'package:fuetime_app/widgets/review_dialog.dart';

class NewUserProfileScreen extends StatefulWidget {
  final Profile profile;
  final bool isCurrentUser;

  const NewUserProfileScreen({
    Key? key,
    required this.profile,
    this.isCurrentUser = false,
  }) : super(key: key);

  @override
  State<NewUserProfileScreen> createState() => _NewUserProfileScreenState();
}

class _NewUserProfileScreenState extends State<NewUserProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final ReviewProvider _reviewProvider;
  final ScrollController _scrollController = ScrollController();
  late Profile _currentProfile;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _reviewProvider = context.read<ReviewProvider>();
    _currentProfile = widget.profile; // This is fine as it's just the initial assignment
    _loadReviews();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Listen for auth state changes
    final authProvider = Provider.of<AuthProvider>(context, listen: true);
    
    // If this is the current user's profile, update from auth provider
    if (widget.isCurrentUser && authProvider.userInfo != null) {
      // Create a new profile from the updated user info
      final updatedProfile = Profile(
        id: authProvider.userInfo!['id']?.toString() ?? _currentProfile.id,
        username: authProvider.userInfo!['username']?.toString() ?? _currentProfile.username,
        email: authProvider.userInfo!['email']?.toString() ?? _currentProfile.email,
        fullName: authProvider.userInfo!['full_name']?.toString() ?? _currentProfile.fullName,
        userType: authProvider.userInfo!['user_type']?.toString() ?? _currentProfile.userType,
        phoneNumber: authProvider.userInfo!['phone']?.toString() ?? _currentProfile.phoneNumber,
        bio: authProvider.userInfo!['bio']?.toString() ?? _currentProfile.bio,
        profession: authProvider.userInfo!['profession']?.toString() ?? _currentProfile.profession,
        location: authProvider.userInfo!['location']?.toString() ?? _currentProfile.location,
        education: authProvider.userInfo!['education']?.toString() ?? _currentProfile.education,
        experience: authProvider.userInfo!['experience']?.toString() ?? _currentProfile.experience,
        skills: authProvider.userInfo!['skills'] is String 
            ? authProvider.userInfo!['skills'] 
            : _currentProfile.skills,
        hourlyRate: authProvider.userInfo!['hourly_rate'] != null 
            ? (authProvider.userInfo!['hourly_rate'] is num 
                ? (authProvider.userInfo!['hourly_rate'] as num).toDouble() 
                : double.tryParse(authProvider.userInfo!['hourly_rate'].toString()))
            : _currentProfile.hourlyRate,
        rateType: authProvider.userInfo!['rate_type']?.toString() ?? _currentProfile.rateType,
        photoUrl: authProvider.userInfo!['profile_photo']?.toString() ?? 
                 authProvider.userInfo!['photo_url']?.toString() ?? 
                 _currentProfile.photoUrl,
        dateOfBirth: _currentProfile.dateOfBirth, // Keep existing if not in userInfo
        averageRating: _currentProfile.averageRating,
        totalReviews: _currentProfile.totalReviews,
        isOnline: _currentProfile.isOnline,
        profileViews: _currentProfile.profileViews,
        isVerified: _currentProfile.isVerified,
        verificationRequested: _currentProfile.verificationRequested,
      );
      
      if (mounted) {
        setState(() {
          _currentProfile = updatedProfile;
        });
      }
    }
    
    // Refresh reviews when the widget is rebuilt
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    final profileId = _currentProfile.id;
    if (profileId.isNotEmpty) {
      await _reviewProvider.fetchReviews(profileId);
    }
  }

  Future<void> _showReviewDialog() async {
    final authProvider = context.read<AuthProvider>();
    
    if (!authProvider.isAuthenticated) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please login to write a review'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    final profileId = _currentProfile.id;
    if (profileId.isEmpty) return;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ReviewDialog(
        targetUserId: profileId,
        targetUserName: _currentProfile.fullName,
      ),
    );

    if (result == true && mounted) {
      // Refresh reviews after submitting
      await _loadReviews();
      // Scroll to reviews section
      _scrollToReviews();
    }
  }

  void _scrollToReviews() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _buildTabButton(String text, int index) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _tabController.animateTo(index);
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: _tabController.index == index 
                ? Theme.of(context).primaryColor 
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              color: _tabController.index == index 
                  ? Colors.white 
                  : Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildTabContent() {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 100,
        maxHeight: 300, // Maximum height for the tab content
      ),
      child: TabBarView(
        controller: _tabController,
        physics: const ClampingScrollPhysics(),
        children: [
          // Details Tab
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: _buildSection(
              context,
              title: 'Details',
              icon: Icons.person_outline,
              child: Column(
                children: [
                  _buildDetailItem(
                    context,
                    icon: Icons.email_outlined,
                    title: 'Email',
                    value: _formatEmail(_currentProfile.email),
                  ),
                  _buildDetailItem(
                    context,
                    icon: Icons.phone_outlined,
                    title: 'Phone',
                    value: _formatPhoneNumber(_currentProfile.phoneNumber),
                  ),
                  _buildDetailItem(
                    context,
                    icon: Icons.cake_outlined,
                    title: 'Date of Birth',
                    value: _formatDateOfBirth(_currentProfile.dateOfBirth),
                  ),
                  _buildDetailItem(
                    context,
                    icon: Icons.school_outlined,
                    title: 'Education',
                    value: _currentProfile.education ?? 'Not specified',
                  ),
                  _buildDetailItem(
                    context,
                    icon: Icons.work_outline,
                    title: 'Experience',
                    value: _currentProfile.experience != null && _currentProfile.experience!.isNotEmpty
                        ? '${_currentProfile.formattedExperience} ${int.tryParse(_currentProfile.formattedExperience ?? '') == 1 ? 'year' : 'years'} of experience'
                        : 'Not specified',
                  ),
                  // Display the most relevant location information
                  if (_currentProfile.currentLocation != null || 
                      _currentProfile.location != null ||
                      _currentProfile.livelocation != null)
                    _buildDetailItem(
                      context,
                      icon: Icons.location_on_outlined,
                      title: 'Location',
                      value: _formatLocation(
                        _currentProfile.currentLocation ?? 
                        _currentProfile.livelocation ?? 
                        _currentProfile.location
                      ),
                    ),
                  if (_currentProfile.hourlyRate != null && 
                      _currentProfile.hourlyRate! > 0)
                    _buildDetailItem(
                      context,
                      icon: Icons.currency_rupee,
                      title: 'Rate',
                      value: '₹${_currentProfile.hourlyRate!.toStringAsFixed(2)}/${_currentProfile.rateType}',
                    ),
                  if (_currentProfile.skills != null && _currentProfile.skills!.isNotEmpty)
                    _buildSkillsSection(context),
                ],
              ),
            ),
          ),
          
          // Posts Tab
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.post_add, size: 50, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No portfolio items yet',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
          
          // Reviews Tab
          Consumer<ReviewProvider>(
            builder: (context, reviewProvider, _) {
              final reviews = reviewProvider.reviews;
              final isLoading = reviewProvider.isLoading;
              
              if (isLoading) {
                return const Center(child: CircularProgressIndicator());
              }
              
              if (reviews.isEmpty) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.reviews, size: 50, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'No reviews yet',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                );
              }
              
              return ListView.builder(
                physics: const ClampingScrollPhysics(),
                itemCount: reviews.length,
                itemBuilder: (context, index) {
                  final review = reviews[index];
                  return _buildReviewItem(review);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use _currentProfile throughout the widget to ensure we have the latest data
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_currentProfile.fullName),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile Header Section
            _buildProfileHeader(),
            
            // Main Content
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // About Section - Enhanced
                  Card(
                    margin: const EdgeInsets.only(bottom: 16.0),
                    elevation: 2.0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                      side: BorderSide(
                        color: Theme.of(context).dividerColor.withOpacity(0.1),
                        width: 1.0,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12.0),
                      onTap: () {},
                      child: Container(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6.0),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    size: 20,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                ),
                                const SizedBox(width: 8.0),
                                Text(
                                  'About',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12.0),
                            Text(
                              _currentProfile.bio?.isNotEmpty == true 
                                  ? _currentProfile.bio! 
                                  : 'No bio available',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.8),
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Tab Buttons
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 8.0),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildTabButton('Details', 0),
                        _buildTabButton('Portfolio', 1),
                        _buildTabButton('Reviews', 2),
                      ],
                    ),
                  ),
                  
                  // Tab Content
                  _buildTabContent(),
                  
                  const SizedBox(height: 16),
                  
                  // Work Experience Section
                  if (_currentProfile.workExperience != null && 
                      _currentProfile.workExperience!.isNotEmpty)
                    _buildWorkExperienceSection(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Format date of birth for display
  String _formatDateOfBirth(DateTime? date) {
    if (date == null) return 'Not specified';
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatLocation(String? location) {
    if (location == null || location.trim().isEmpty) return 'Not specified';
    
    // Clean up the location string
    String formatted = location.trim();
    
    // Remove any JSON formatting or unwanted characters
    if (formatted.startsWith('{"address":"')) {
      try {
        // Try to parse as JSON if it's in that format
        final jsonMatch = RegExp(r'"address"\s*:\s*"([^"]+)"').firstMatch(formatted);
        if (jsonMatch != null && jsonMatch.groupCount >= 1) {
          formatted = jsonMatch.group(1) ?? formatted;
        }
      } catch (e) {
        // If parsing fails, just use the original string
        developer.log('Error parsing location JSON: $e');
      }
    }
    
    // Remove any remaining quotes or brackets
    formatted = formatted
        .replaceAll('"', '')
        .replaceAll('{', '')
        .replaceAll('}', '')
        .replaceAll('[', '')
        .replaceAll(']', '');
    
    // Capitalize the first letter of each word for better readability
    if (formatted.isNotEmpty) {
      formatted = formatted
          .split(' ')
          .map((word) => word.isNotEmpty ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}' : '')
          .join(' ');
    }
    
    // Handle common location formatting issues
    formatted = formatted
        .replaceAll(' ,', ',')  // Remove spaces before commas
        .replaceAll(',,', ',')  // Remove double commas
        .replaceAll(RegExp(r'\s+'), ' ')  // Replace multiple spaces with one
        .trim();
    
    // Ensure proper comma separation for address parts
    final parts = formatted.split(',').map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
    formatted = parts.join(', ');
    
    return formatted.isNotEmpty ? formatted : 'Location not specified';
  }
  
  // Format phone number for display (e.g., +91 9**** 43210) and mask first 4 digits of the actual number
  String _formatPhoneNumber(String? phoneNumber) {
    if (phoneNumber == null || phoneNumber.isEmpty) {
      return 'Not specified';
    }
    
    final digits = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    
    if (digits.isEmpty) {
      return 'Not specified';
    }
    
    // Mask the first 4 digits of the actual phone number (excluding country code)
    String maskedNumber;
    if (digits.length == 10) {
      // For 10-digit numbers, mask first 4 digits after +91
      maskedNumber = '+91 ${'*' * 4}${digits.substring(4, 9)} ${digits.substring(9)}';
    } else if (digits.length == 12 && digits.startsWith('91')) {
      // For 12-digit numbers starting with 91, mask first 4 digits after country code
      maskedNumber = '+${digits.substring(0, 2)} ${'*' * 4}${digits.substring(6, 10)} ${digits.substring(10)}';
    } else if (digits.length > 4) {
      // For other formats, just mask first 4 digits after any prefix
      maskedNumber = digits.replaceRange(0, 4, '****');
    } else {
      // If too short, return as is
      return phoneNumber;
    }
    
    return maskedNumber;
  }
  
  // Format email to mask first 4 characters
  String _formatEmail(String? email) {
    if (email == null || email.isEmpty) {
      return 'Not specified';
    }
    
    final atIndex = email.indexOf('@');
    
    if (atIndex == -1 || email.length <= 4) {
      return email;
    }
    
    final maskedLocalPart = '****' + email.substring(4, atIndex);
    final domain = email.substring(atIndex);
    
    return maskedLocalPart + domain;
  }

  Future<void> _makePhoneCall() async {
    final phoneNumber = _currentProfile.phoneNumber;
    if (phoneNumber == null || phoneNumber.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No phone number available')),
        );
      }
      return;
    }

    final callProvider = Provider.of<CallProvider>(context, listen: false);
    final walletProvider = Provider.of<WalletProvider>(context, listen: false);

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    try {
      // Ensure calleeId is properly formatted as a string
      final calleeId = _currentProfile.id.toString();
      
      // Attempt to initiate call with wallet deduction
      final success = await callProvider.initiateCall(
        calleeId: calleeId,
        walletProvider: walletProvider,
      );

      if (!mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      if (success) {
        // Launch phone dialer
        final phoneUri = Uri(scheme: 'tel', path: phoneNumber);
        try {
          if (await canLaunchUrl(phoneUri)) {
            await launchUrl(phoneUri);
          } else {
            throw 'Could not launch phone app';
          }
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to open dialer: $e')),
          );
        }
      } else {
        // Check if it's an insufficient balance error
        if (callProvider.error?.contains('Insufficient balance') == true) {
          showDialog(
            context: context,
            builder: (context) => InsufficientBalanceDialog(
              requiredAmount: 2.5,
              onAddMoney: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const WalletScreen(),
                  ),
                );
              },
            ),
          );
        } else {
          // Show other error
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(callProvider.error ?? 'Failed to initiate call')),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Widget _buildProfileHeader() {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.yellow.shade100,
            Colors.purple.shade50,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Stack(
            alignment: Alignment.center,
            children: [
              // Profile Image
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: GestureDetector(
                  onTap: () => _showFullImageDialog(_currentProfile.photoUrl),
                  child: ClipOval(
                    child: _buildProfileImage(_currentProfile.photoUrl),
                  ),
                ),
              ),
              // Online Status Indicator
              if (_currentProfile.isOnline)
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Name and Profession
          Text(
            _currentProfile.fullName,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          if (_currentProfile.profession != null && _currentProfile.profession!.isNotEmpty)
            Text(
              _currentProfile.profession!,
              style: textTheme.titleMedium?.copyWith(
                color: Colors.black54,
              ),
            ),
          const SizedBox(height: 16),
          // Stats
          Consumer<ReviewProvider>(
            builder: (context, reviewProvider, _) {
              final reviews = reviewProvider.reviews;
              final reviewCount = reviews.length;
              final averageRating = reviews.isNotEmpty 
                  ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length
                  : 0.0;
              
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(
                    '$reviewCount',
                    'Reviews',
                  ),
                  _buildStatItem(
                    averageRating.toStringAsFixed(1),
                    'Rating',
                  ),
                  _buildStatItem(
                    '${_currentProfile.profileViews}',
                    'Views',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          // Action Buttons
          if (!widget.isCurrentUser) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.phone,
                      label: 'Call',
                      onPressed: _makePhoneCall,
                      backgroundColor: Colors.green,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.rate_review,
                      label: 'Review',
                      onPressed: _showReviewDialog,
                      backgroundColor: Colors.orange,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final userId = int.tryParse(_currentProfile.id);
                        if (userId != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChatDetailScreen(
                                otherUserId: userId,
                                otherUserName: _currentProfile.fullName,
                                otherUserPhoto: _currentProfile.photoUrl,
                              ),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Could not start chat: Invalid user ID')),
                          );
                        }
                      },
                      icon: const Icon(Icons.message, size: 12),
                      label: const Text(
                        'Message',
                        style: TextStyle(fontSize: 11),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        side: const BorderSide(color: Colors.blue),
                        foregroundColor: Colors.blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required Color backgroundColor,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildProfileImage(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) {
      return Container(
        color: Colors.grey[200],
        child: const Icon(Icons.person, size: 60, color: Colors.grey),
      );
    }

    // Use ApiService to get the correct image URL
    final imageUrl = ApiService.getProfileImageUrl(photoUrl);
    
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      placeholder: (context, url) => Container(
        color: Colors.grey[200],
        child: const Center(
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (context, url, error) {
        // Log the error for debugging
        developer.log('Error loading profile image: $error', name: 'ProfileImage');
        developer.log('Image URL: $url', name: 'ProfileImage');
        
        return Container(
          color: Colors.grey[200],
          child: const Icon(Icons.person, size: 60, color: Colors.grey),
        );
      },
    );
  }

  Widget _buildStatItem(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).primaryColor),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Theme.of(context).primaryColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkillsSection(BuildContext context) {
    // Convert skills string to list if needed
    final skillsString = _currentProfile.skills ?? '';
    final skillsList = skillsString.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    
    if (skillsList.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.star, color: Colors.orange, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Skills',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: skillsList.map((skill) {
                    return Chip(
                      label: Text(
                        skill,
                        style: const TextStyle(fontSize: 12),
                      ),
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkExperienceSection(BuildContext context) {
    final workExperience = _currentProfile.workExperience ?? [];
    
    if (workExperience.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return _buildSection(
      context,
      title: 'Work Experience',
      icon: Icons.work_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...workExperience.map((work) => _buildWorkExperienceItem(work)).toList(),
        ],
      ),
    );
  }

  Widget _buildWorkExperienceItem(String company) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.purple.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.business, color: Colors.purple, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  company,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Company',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildCompactRatingStars(double rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        return Icon(
          index < rating.floor()
              ? Icons.star
              : index < rating.ceil()
                  ? Icons.star_half
                  : Icons.star_border,
          color: Colors.amber,
          size: 12,
        );
      }),
    );
  }

  void _navigateToUserProfile(String userId) async {
    try {
      developer.log('Attempting to load profile for user ID: $userId');
      
      // Show loading indicator
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          },
        );
      }

      try {
        // Fetch the user's profile data using the existing ApiService instance
        final apiService = ApiService();
        developer.log('Calling getUserProfile with userId: $userId');
        final response = await apiService.getUserProfile(userId);
        
        if (mounted) {
          // Close the loading dialog
          Navigator.of(context, rootNavigator: true).pop();
          
          if (response.isNotEmpty) {
            developer.log('Successfully fetched profile data: $response');
            try {
              final profile = Profile.fromJson(response);
              if (mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => NewUserProfileScreen(
                      profile: profile,
                      isCurrentUser: false,
                    ),
                  ),
                );
              }
            } catch (e) {
              developer.log('Error parsing profile data: $e');
              throw Exception('Failed to parse profile data');
            }
          } else {
            throw Exception('Empty response from server');
          }
        }
      } catch (e) {
        developer.log('Error in getUserProfile: $e');
        rethrow;
      }
    } catch (e) {
      developer.log('Error in _navigateToUserProfile: $e');
      if (mounted) {
        // Close the loading dialog if it's still open
        Navigator.of(context, rootNavigator: true).pop();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not load user profile: ${e.toString()}'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _navigateToUserProfile(userId),
            ),
          ),
        );
      }
    }
  }

  void _showFullImageDialog(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No image available')),
      );
      return;
    }

    final imageUrl = ApiService.getProfileImageUrl(photoUrl);
    
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: Stack(
            children: [
              // Tap to close background
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: double.infinity,
                  height: double.infinity,
                  color: Colors.transparent,
                ),
              ),
              // Image container
              Center(
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.9,
                    maxHeight: MediaQuery.of(context).size.height * 0.8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.contain,
                      placeholder: (context, url) => Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error_outline, size: 48, color: Colors.grey),
                              SizedBox(height: 8),
                              Text(
                                'Failed to load image',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Close button
              Positioned(
                top: 40,
                right: 20,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
              // User name overlay
              Positioned(
                bottom: 40,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _currentProfile.fullName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReviewItem(ReviewModel.Review review) {
    // Debug log for review data
    developer.log('Building review item - Reviewer: ${review.reviewerName}, ID: ${review.reviewerId}, Photo: ${review.reviewerPhotoUrl}', name: 'ReviewItem');
    
    return Container(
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
        border: Border.all(
          color: Colors.grey.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => _navigateToUserProfile(review.reviewerId),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.orange.withOpacity(0.3),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.orange.withOpacity(0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.grey[100],
                      child: review.reviewerPhotoUrl != null && review.reviewerPhotoUrl!.isNotEmpty
                          ? ClipOval(
                              child: CachedNetworkImage(
                                imageUrl: review.reviewerPhotoUrl!.startsWith('http') 
                                    ? review.reviewerPhotoUrl! 
                                    : ApiService.getProfileImageUrl(review.reviewerPhotoUrl!),
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.person, size: 24, color: Colors.grey),
                                ),
                                errorWidget: (context, url, error) => const Icon(Icons.person, size: 24, color: Colors.grey),
                              ),
                            )
                          : const Icon(Icons.person, size: 24, color: Colors.grey),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => _navigateToUserProfile(review.reviewerId),
                        child: Text(
                          review.reviewerName,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: Colors.blue.shade700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildCompactRatingStars(review.rating),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              review.rating.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.orange.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    review.formattedDate,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.grey.withOpacity(0.1),
                  width: 1,
                ),
              ),
              child: Text(
                review.comment,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


