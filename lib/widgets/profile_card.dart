import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/screens/new_user_profile_screen.dart';
import 'package:fuetime_app/screens/chat/chat_detail_screen.dart';
import 'package:fuetime_app/providers/call_provider.dart';
import 'package:fuetime_app/providers/wallet_provider.dart';
import 'package:fuetime_app/widgets/insufficient_balance_dialog.dart';
import 'package:fuetime_app/screens/wallet/wallet_screen.dart';
import 'package:fuetime_app/widgets/distance_widget.dart';
import 'package:fuetime_app/widgets/verification_badge.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fuetime_app/providers/saved_user_provider.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/widgets/report_user_dialog.dart';

class ProfileCard extends StatefulWidget {
  static const double _cardElevation = 2.0;
  static const double _cardBorderRadius = 16.0;
  static const double _profileImageSize = 90.0;
  static const double _profileImageBorderWidth = 3.0;
  static const double _onlineIndicatorSize = 14.0;
  static const double _onlineIndicatorBorderWidth = 2.0;
  const ProfileCard({
    super.key,
    required this.profile,
    this.onTap,
    this.showDetails = true,
    this.isOnline = false,
    this.showDistance = false,
  });

  final Profile profile;
  final VoidCallback? onTap;
  final bool showDetails;
  final bool isOnline;
  final bool showDistance;

  @override
  _ProfileCardState createState() => _ProfileCardState();
}

class _ProfileCardState extends State<ProfileCard> {
  late Profile _currentProfile;

  @override
  void initState() {
    super.initState();
    _currentProfile = widget.profile;
  }

  void _handleTap(BuildContext context) {
    widget.onTap?.call();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => NewUserProfileScreen(
          profile: _currentProfile,
          isCurrentUser: _currentProfile.id.toString() == Provider.of<AuthProvider>(context, listen: false).userInfo?['id']?.toString(),
        ),
      ),
    );
  }

  // Share profile information
  Future<void> _shareProfile(BuildContext context) async {
    try {
      final StringBuffer shareText = StringBuffer();
      
      // Add header with name and profession
      shareText.writeln('🌟 *${widget.profile.fullName}*');
      if (widget.profile.displayProfession.isNotEmpty) {
        shareText.writeln('🎯 ${widget.profile.displayProfession}');
      }
      shareText.writeln('\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');
      
      // Add bio if available
      if (widget.profile.bio?.isNotEmpty == true) {
        shareText.writeln('📝 *About Me:*\n${widget.profile.bio}\n');
      }
      
      // Add experience and rate if available
      bool hasDetails = false;
      if (widget.profile.experience != null) {
        shareText.writeln('⭐ *Experience:* ${widget.profile.formattedExperience}');
        hasDetails = true;
      }
      
      if (widget.profile.hourlyRate != null && (double.tryParse(widget.profile.hourlyRate.toString()) ?? 0) > 0) {
        shareText.writeln('💰 *Rate:* ${widget.profile.formattedRate}/hr');
        hasDetails = true;
      }
      
      if (hasDetails) {
        shareText.writeln('');
      }
      
      // Add call-to-action with app link
      shareText.writeln('✨ *Let\'s Connect on FueTime!* ✨\n');
      shareText.writeln('Download the app now:\nhttps://fuetime.app');
      shareText.writeln('\n#FueTime #ProfessionalNetwork #FindYourTalent');
      
      await Share.share(
        shareText.toString().trim(),
        subject: '🌟 Meet ${widget.profile.fullName} on FueTime!',
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to share profile')),
      );
    }
  }

  // Handle call button press with wallet deduction
  Future<void> _handleCallButtonPressed(BuildContext context) async {
    if (widget.profile.phoneNumber?.isEmpty ?? true) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number available')),
      );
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
      final calleeId = widget.profile.id.toString();
      
      // Attempt to initiate call with wallet deduction
      final success = await callProvider.initiateCall(
        calleeId: calleeId,
        walletProvider: walletProvider,
      );

      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      if (success) {
        // Launch phone dialer
        final phoneUri = Uri(scheme: 'tel', path: widget.profile.phoneNumber);
        try {
          if (await canLaunchUrl(phoneUri)) {
            await launchUrl(phoneUri);
          } else {
            throw 'Could not launch phone app';
          }
        } catch (e) {
          if (!context.mounted) return;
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
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // Build a placeholder avatar with initials
  Widget _buildPlaceholderAvatar(ThemeData theme, Profile profile) {
    final String? initials = _getInitials(widget.profile.fullName);
    
    return Container(
      width: ProfileCard._profileImageSize - (ProfileCard._profileImageBorderWidth * 2),
      height: ProfileCard._profileImageSize - (ProfileCard._profileImageBorderWidth * 2),
      decoration: BoxDecoration(
        color: theme.primaryColor.withValues(red: 0.1, green: 0.1, blue: 0.1, alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          initials ?? '?',
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // Helper method to get initials from name
  String? _getInitials(String? name) {
    if (name == null || name.isEmpty) return null;
    final names = name.trim().split(' ');
    if (names.length == 1) return names[0][0].toUpperCase();
    return '${names[0][0]}${names.last[0]}'.toUpperCase();
  }

  // Build the header background (no color)
  Widget _buildHeaderBackground() {
    return const SizedBox(height: 30);
  }

  // Build the profile image with online status indicator
  Widget _buildProfileImage(ThemeData theme) {
    return SizedBox(
      width: ProfileCard._profileImageSize,
      height: ProfileCard._profileImageSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Profile image
          Positioned(
            top: -8, // Raise the image slightly for better alignment
            child: Container(
              width: ProfileCard._profileImageSize,
              height: ProfileCard._profileImageSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: ProfileCard._profileImageBorderWidth,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(25),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipOval(
                child: (widget.profile.photoUrl?.isNotEmpty ?? false)
                    ? CachedNetworkImage(
                        imageUrl: ApiService.getProfileImageUrl(widget.profile.photoUrl),
                        fit: BoxFit.cover,
                        width: ProfileCard._profileImageSize - (ProfileCard._profileImageBorderWidth * 2),
                        height: ProfileCard._profileImageSize - (ProfileCard._profileImageBorderWidth * 2),
                        placeholder: (context, url) => Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              theme.primaryColor,
                            ),
                            strokeWidth: 2,
                          ),
                        ),
                        errorWidget: (context, url, error) {
                          debugPrint('Error loading profile image: $error');
                          return _buildPlaceholderAvatar(theme, _currentProfile);
                        },
                        httpHeaders: const {
                          'Cache-Control': 'max-age=3600', // Cache for 1 hour
                        },
                      )
                    : _buildPlaceholderAvatar(theme, _currentProfile),
              ),
            ),
          ),
          // Online status dot
          if (_currentProfile.isOnline)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: ProfileCard._onlineIndicatorSize,
                height: ProfileCard._onlineIndicatorSize,
                decoration: BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: ProfileCard._onlineIndicatorBorderWidth,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Build the profile information section
  Widget _buildProfileInfo(BuildContext context, ThemeData theme) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _currentProfile.fullName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (_currentProfile.isVerified == true)
                          VerificationBadge.withTooltip(
                            isVerified: true,
                            size: 18,
                          ),
                      ],
                    ),
                    if (_currentProfile.displayProfession.isNotEmpty)
                      Text(
                        _currentProfile.displayProfession,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (widget.showDistance && _currentProfile.latitude != null && _currentProfile.longitude != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2.0),
                  child: DistanceWidget(
                    userId: _currentProfile.id,
                    profile: _currentProfile,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.primaryColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                    loadingText: '...',
                    errorText: '',
                  ),
                ),
              Consumer<SavedUserProvider>(
                builder: (context, savedUserProvider, child) {
                  // Get the saved state directly from provider without modifying local state
                  // This prevents infinite rebuild loops
                  final isSaved = savedUserProvider.isUserSaved(_currentProfile.id.toString());

                  return PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 20.0),
                    onSelected: (value) async {
                      if (value == 'save_toggle') {
                        final scaffoldMessenger = ScaffoldMessenger.of(context);
                        
                        Map<String, dynamic> result;
                        try {
                          result = await savedUserProvider.toggleSaveUser(
                            _currentProfile.id.toString(),
                            isCurrentlySaved: isSaved,
                          );
                          
                          if (mounted) {
                            if (result['success'] == true) {
                              // No need to call setState - provider will notify listeners
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: Text(!isSaved ? 'User saved' : 'User unsaved'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } else {
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: Text(result['message'] ?? 'Failed to save user'),
                                  backgroundColor: Theme.of(context).colorScheme.error,
                                ),
                              );
                            }
                          }
                        } catch (e) {
                          if (mounted) {
                            scaffoldMessenger.showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: Theme.of(context).colorScheme.error,
                              ),
                            );
                          }
                        }
                      } else if (value == 'report') {
                        final scaffoldMessenger = ScaffoldMessenger.of(context);
                        final theme = Theme.of(context);
                        final result = await showDialog<bool>(
                          context: context,
                          builder: (_) => ReportUserDialog(userId: _currentProfile.id.toString()),
                        );

                        if (mounted && result != null) {
                          scaffoldMessenger.showSnackBar(
                            SnackBar(
                              content: Text(result
                                  ? 'User reported successfully.'
                                  : 'Failed to report user.'),
                              backgroundColor: result ? Colors.green : theme.colorScheme.error,
                            ),
                          );
                        }
                      }
                    },
                    itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'save_toggle',
                        child: ListTile(
                          leading: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
                          title: Text(isSaved ? 'Unsave user' : 'Save user'),
                        ),
                      ),
                      const PopupMenuItem<String>(
                        value: 'report',
                        child: ListTile(
                          leading: Icon(Icons.report_gmailerrorred),
                          title: Text('Report this user'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
          
          // Rating
          const SizedBox(height: 4),
          _buildRatingStars(_currentProfile.averageRating, _currentProfile.totalReviews),
        ],
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // If this is the current user's profile, listen for auth updates
    final authProvider = Provider.of<AuthProvider>(context, listen: true);
    if (authProvider.userInfo != null && 
        authProvider.userInfo!['id']?.toString() == _currentProfile.id.toString()) {
      // Create an updated profile with the latest data
      _currentProfile = Profile(
        id: _currentProfile.id.toString(),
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
        dateOfBirth: _currentProfile.dateOfBirth,
        averageRating: _currentProfile.averageRating,
        totalReviews: _currentProfile.totalReviews,
        isOnline: _currentProfile.isOnline,
        profileViews: _currentProfile.profileViews,
        isVerified: _currentProfile.isVerified,
        verificationRequested: _currentProfile.verificationRequested,
      );
      
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool hasSkills = (_currentProfile.skills ?? '').trim().isNotEmpty;
    
    return Card(
      key: ValueKey('profile_card_${_currentProfile.id}'),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      elevation: ProfileCard._cardElevation,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ProfileCard._cardBorderRadius),
      ),
      child: InkWell(
        onTap: () => _handleTap(context),
        borderRadius: BorderRadius.circular(ProfileCard._cardBorderRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeaderBackground(),
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Profile row with cached widgets
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Profile image
                      _buildProfileImage(theme),
                      const SizedBox(width: 16),
                      // Profile info with cached text styles
                      Expanded(
                        child: _buildProfileInfo(context, theme),
                      ),
                    ],
                  ),
                  
                  // Info grid with cached values
                  if (widget.showDetails) ...[
                    const SizedBox(height: 16),
                    _buildInfoGrid(theme),
                    
                    // Skills section with cached value
                    if (hasSkills) ...[
                      const SizedBox(height: 12),
                      _buildSkillsSection(theme),
                    ],
                  ],
                ],
              ),
            ),
            
            // Bio section removed as per request
          ],
        ),
      ),
    );
  }

  // Build rating stars with review count
  Widget _buildRatingStars(double? rating, int? reviewCount) {
    // Handle null or invalid rating
    final validRating = rating ?? 0.0;
    final fullStars = validRating.floor();
    final hasHalfStar = (validRating - fullStars) >= 0.5;
    
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Full stars
        for (int i = 0; i < fullStars; i++)
          const Icon(
            Icons.star,
            color: Colors.amber,
            size: 16,
          ),
        
        // Half star if needed
        if (hasHalfStar)
          const Icon(
            Icons.star_half,
            color: Colors.amber,
            size: 16,
          ),
        
        // Empty stars
        for (int i = 0; i < 5 - fullStars - (hasHalfStar ? 1 : 0); i++)
          const Icon(
            Icons.star_border,
            color: Colors.amber,
            size: 16,
          ),
        
        // Review count
        if ((reviewCount ?? 0) > 0) ...[
          const SizedBox(width: 4),
          Text(
            '(${reviewCount!})',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }


  // Build info grid with user details
  Widget _buildInfoGrid(ThemeData theme) {
    final items = <Widget>[];
    const double itemHeight = 52.0; // Slightly increased height for better spacing
    
    // Only log in debug mode
    assert(() {
      developer.log('\n=== DEBUG: ProfileCard Data ===');
      developer.log('1. Experience Data:');
      developer.log('   - raw experience: ${widget.profile.experience} (${widget.profile.experience?.runtimeType})');
      developer.log('   - formattedExperience: ${widget.profile.formattedExperience}');
      developer.log('   - education: ${widget.profile.education}');
      developer.log('   - location: ${widget.profile.location}');
      developer.log('   - hourlyRate: ${widget.profile.hourlyRate}');
      developer.log('   - formattedRate: ${widget.profile.formattedRate}');
      developer.log('   - formattedRateType: ${widget.profile.formattedRateType}');
      developer.log('   - skills: ${widget.profile.skills}');
      developer.log('   - bio: ${widget.profile.bio}');
      developer.log('   - currentLocation: ${widget.profile.currentLocation}');
      developer.log('==============================\n');
      return true;
    }());
    
    // Add experience if available
    if (widget.profile.formattedExperience != null) {
      final expValue = widget.profile.formattedExperience!;
      // Only show if we have a valid number
      if (expValue.isNotEmpty && int.tryParse(expValue) != null) {
        items.add(
          SizedBox(
            height: itemHeight,
            child: _buildInfoItem(
              icon: Icons.work_outline,
              title: 'Experience',
              value: '$expValue Years',
              theme: theme,
            ),
          ),
        );
      }
    } else if (widget.profile.userType == 'worker') {
      // Show placeholder for workers without experience
      items.add(
        SizedBox(
          height: itemHeight,
          child: _buildInfoItem(
            icon: Icons.work_outline,
            title: 'Experience',
            value: 'Not specified',
            theme: theme,
            isPlaceholder: true,
          ),
        ),
      );
    }
    
    // Add education if available
    if (widget.profile.education != null && widget.profile.education!.isNotEmpty) {
      // Truncate education text if too long
      final educationText = widget.profile.education!.length > 15 
          ? '${widget.profile.education!.substring(0, 15)}...' 
          : widget.profile.education!;
          
      items.add(
        SizedBox(
          height: itemHeight,
          child: _buildInfoItem(
            icon: Icons.school_outlined,
            title: 'Education',
            value: educationText,
            theme: theme,
          ),
        ),
      );
    } else if (widget.profile.userType == 'worker') {
      // Show placeholder for workers without education
      items.add(
        SizedBox(
          height: itemHeight,
          child: _buildInfoItem(
            icon: Icons.school_outlined,
            title: 'Education',
            value: 'Not specified',
            theme: theme,
            isPlaceholder: true,
          ),
        ),
      );
    }
    
    // Add current location if available
    final locationToShow = widget.profile.currentLocation ?? widget.profile.location;
    if (locationToShow != null && locationToShow.isNotEmpty) {
      // Truncate location text if too long
      final locationText = locationToShow.length > 20 
          ? '${locationToShow.substring(0, 20)}...' 
          : locationToShow;
          
      items.add(
        SizedBox(
          height: itemHeight,
          child: _buildInfoItem(
            icon: Icons.location_on_outlined,
            title: 'Location',
            value: locationText,
            theme: theme,
          ),
        ),
      );
    } else {
      // Show placeholder for missing location
      items.add(
        SizedBox(
          height: itemHeight,
          child: _buildInfoItem(
            icon: Icons.location_off_outlined,
            title: 'Location',
            value: 'Not specified',
            theme: theme,
            isPlaceholder: true,
          ),
        ),
      );
    }
    
    // Add rate if available (only for workers)
    if (widget.profile.userType == 'worker') {
      if (widget.profile.formattedRate != null) {
        items.add(
          SizedBox(
            height: itemHeight,
            child: _buildInfoItem(
              icon: Icons.currency_rupee,
              title: 'Rate',
              value: '${widget.profile.formattedRate}${widget.profile.formattedRateType}',
              theme: theme,
              isRate: true,
            ),
          ),
        );
      } else {
        // Show placeholder for workers without rate
        items.add(
          SizedBox(
            height: itemHeight,
            child: _buildInfoItem(
              icon: Icons.currency_rupee,
              title: 'Rate',
              value: 'Not specified',
              theme: theme,
              isPlaceholder: true,
            ),
          ),
        );
      }
    }
    
    // If no items, return empty container
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    
    // Add empty items to maintain grid layout if needed
    if (items.length.isOdd) {
      items.add(const SizedBox.shrink());
    }
    
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      childAspectRatio: 3.2, // Slightly adjust aspect ratio to fit content better
      children: items,
    );
  }

  // Build a single info item for the grid
  static Widget _buildInfoItem({
    required IconData icon,
    required String title,
    required String value,
    required ThemeData theme,
    bool isPlaceholder = false,
    bool isRate = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: isPlaceholder 
            ? theme.colorScheme.surfaceContainerHighest.withAlpha(13) // Lighter for placeholders
            : theme.colorScheme.surfaceContainerHighest.withAlpha(26), // 0.1 opacity
        borderRadius: BorderRadius.circular(6),
        border: isPlaceholder 
            ? Border.all(color: theme.dividerColor.withAlpha(128), width: 0.5)
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          isRate
              ? Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isPlaceholder 
                        ? theme.hintColor.withAlpha(25)
                        : theme.primaryColor.withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '₹',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isPlaceholder 
                          ? theme.hintColor.withAlpha(178) 
                          : theme.primaryColor,
                      height: 1.0,
                    ),
                  ),
                )
              : Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isPlaceholder 
                        ? theme.hintColor.withAlpha(25)
                        : theme.primaryColor.withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon, 
                    size: 12, 
                    color: isPlaceholder 
                        ? theme.hintColor.withAlpha(178) 
                        : theme.primaryColor,
                  ),
                ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isPlaceholder 
                        ? theme.hintColor.withAlpha(178)
                        : theme.hintColor,
                    fontSize: 10,
                    letterSpacing: 0.3,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: isPlaceholder ? FontWeight.normal : FontWeight.w600,
                    fontSize: 12,
                    height: 1.1,
                    color: isPlaceholder 
                        ? theme.hintColor.withAlpha(204)
                        : theme.textTheme.bodyLarge?.color,
                    fontStyle: isPlaceholder ? FontStyle.italic : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Build skills section with chips and action buttons
  Widget _buildSkillsSection(ThemeData theme) {
    if (widget.profile.skills == null || widget.profile.skills!.isEmpty) return const SizedBox.shrink();
    
    final skillList = widget.profile.skills!.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (skillList.isEmpty) return const SizedBox.shrink();
    
    return Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Skills',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: skillList.take(5).map((skill) => Chip(
              label: Text(
                skill,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                ),
              ),
              backgroundColor: theme.colorScheme.surfaceContainerHighest.withAlpha(26), // 0.1 opacity
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            )).toList(),
          ),
          const SizedBox(height: 16),
          // Action buttons row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Call button
              _buildActionButton(
                context: context,
                icon: Icons.call,
                label: 'Call',
                onPressed: () => _handleCallButtonPressed(context),
                backgroundColor: Colors.green,
              ),
              // Chat button
              _buildActionButton(
                context: context,
                icon: Icons.chat_bubble_outline,
                label: 'Chat',
                onPressed: () {
                  final currentUserId = Provider.of<AuthProvider>(context, listen: false).userInfo?['id']?.toString() ?? 'unknown';
                  final profileId = widget.profile.id;
                  final parsedUserId = int.tryParse(profileId) ?? 0;

                  debugPrint('🔍 Chat Button Debug:');
                  debugPrint('   Current user ID: $currentUserId');
                  debugPrint('   Profile ID: $profileId (${profileId.runtimeType})');
                  debugPrint('   Parsed user ID: $parsedUserId');
                  debugPrint('   Profile name: ${widget.profile.fullName}');

                  if (parsedUserId == 0) {
                    debugPrint('❌ ERROR: Failed to parse profile ID: $profileId');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Error: Invalid user ID')),
                    );
                    return;
                  }

                  if (parsedUserId.toString() == currentUserId) {
                    debugPrint('❌ ERROR: Cannot chat with yourself');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Cannot chat with yourself')),
                    );
                    return;
                  }

                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => ChatDetailScreen(
                        otherUserId: parsedUserId,
                        otherUserName: widget.profile.fullName,
                        otherUserPhoto: widget.profile.photoUrl,
                      ),
                    ),
                  );
                },
                backgroundColor: theme.colorScheme.primary,
              ),
              // Share button
              _buildActionButton(
                context: context,
                icon: Icons.share,
                label: 'Share',
                onPressed: () {
                  _shareProfile(context);
                },
                backgroundColor: Colors.blue,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Helper method to build action buttons
  static Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required Color backgroundColor,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16),
          label: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: backgroundColor,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            elevation: 0,
          ),
        ),
      ),
    );
  }

}
