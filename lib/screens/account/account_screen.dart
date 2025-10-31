import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/providers/profile_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:fuetime_app/screens/auth/login_screen.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/utils/validators.dart';
import 'package:fuetime_app/screens/saved_users/saved_users_screen.dart';
import 'package:fuetime_app/widgets/stylish_dialog.dart';
// Premium Theme colors
const Color primaryColor = Color(0xFF6C63FF);
const Color secondaryColor = Color(0xFF4A45B1);
const Color backgroundColor = Color(0xFFF8F9FF);
const Color cardColor = Color(0xFFFFFFFF);
const Color textPrimary = Color(0xFF2D3748);
const Color textSecondary = Color(0xFF718096);
const Color errorColor = Color(0xFFE53E3E);
const Color premiumGold = Color(0xFFFFD700);
const Color premiumGradientStart = Color(0xFF667eea);
const Color premiumGradientEnd = Color(0xFF764ba2);

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  Future<Map<String, dynamic>>? _userInfoFuture;
  bool _isLoading = false;
  String? _error;
  String? _profileImageUrl;
  final _bioController = TextEditingController();
  final _nameController = TextEditingController();
  
  // Animation controllers for premium effects
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;
  
  // Cached user data for faster loading
  Map<String, dynamic>? _cachedUserData;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadCachedDataFirst();
    // Don't call _loadUserInfo() immediately - let it be lazy loaded
  }
  
  void _initializeAnimations() {
    // Faster animations for better perceived performance
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 400), // Reduced from 800ms
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 300), // Reduced from 600ms
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 250), // Reduced from 400ms
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );
    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate( // Reduced from 0.8
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOut),
    );
    
    // Start animations immediately for faster perceived load
    _fadeController.forward();
    _slideController.forward();
    _scaleController.forward();
  }
  
  Future<void> _loadCachedDataFirst() async {
    try {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.userInfo != null) {
        setState(() {
          _cachedUserData = authProvider.userInfo;
          _nameController.text = _cachedUserData?['full_name'] ?? '';
          _bioController.text = _cachedUserData?['bio'] ?? '';
          _profileImageUrl = _cachedUserData?['profile_image'] ?? _cachedUserData?['profile_photo'];
        });
        // Trigger lazy loading of fresh data after showing cached data
        _loadUserInfo();
      }
    } catch (e) {
      debugPrint('Error loading cached data: $e');
      // If cached data fails, still try to load fresh data
      _loadUserInfo();
    }
  }

  @override
  void dispose() {
    _bioController.dispose();
    _nameController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  // Launch URL in browser
  Future<void> _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    )) {
      throw Exception('Could not launch $url');
    }
  }

  // Show URL in a dialog
  void _showUrlDialog(BuildContext context, String url, String title) {
    showStylishDialog(
      context: context,
      title: title,
      content: 'You are about to open an external link. Do you want to continue?',
      onConfirm: () {
        Navigator.pop(context);
        _launchURL(url);
      },
    );
  }

  Future<void> _loadUserInfo() async {
    if (_isLoading) return;

    // Don't set loading state immediately if we have cached data
    if (_cachedUserData == null) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final authProvider = context.read<AuthProvider>();
      if (!authProvider.isAuthenticated) {
        throw Exception('User not authenticated. Please sign in again.');
      }

      _userInfoFuture = authProvider.getUserInfo();
      final userData = await _userInfoFuture;

      debugPrint('Loaded user data: $userData');

      if (mounted) {
        if (userData != null) {
          setState(() {
            _cachedUserData = userData; // Update cached data with fresh data
            _nameController.text = userData['full_name'] ?? '';
            _bioController.text = userData['bio'] ?? '';
            _profileImageUrl = userData['profile_image'] ?? userData['profile_photo'];
          });
        } else {
          throw Exception('Failed to load user information');
        }
      }
    } catch (e) {
      debugPrint('Error loading user info: $e');
      if (mounted) {
        setState(() {
          _error = _getUserFriendlyError(e.toString());
        });

        // Only show snackbar for non-authentication errors
        if (!_error!.toLowerCase().contains('sign in')) {
          _showErrorSnackBar(_error!);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updateProfileImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 800,
      );
      
      if (image == null || !mounted) return;
      
      setState(() => _isLoading = true);
      
      final imageFile = File(image.path);
      final fileSize = await imageFile.length();
      
      // Validate image size (max 5MB)
      const maxSize = 5 * 1024 * 1024; // 5MB
      if (fileSize > maxSize) {
        throw Exception('Image size should be less than 5MB');
      }
      
      debugPrint('Selected image: ${image.path}, size: ${fileSize / 1024} KB');
      
      final authProvider = context.read<AuthProvider>();
      final imageUrl = await authProvider.uploadProfileImage(imageFile);
      
      if (!mounted) return;
      debugPrint('Image uploaded successfully. URL: $imageUrl');
      
      // Update the profile image URL in the UI
      setState(() {
        _profileImageUrl = imageUrl;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated successfully')),
      );
      
      // Reload user info
      await _loadUserInfo();
      
      // Get updated user info
      final userInfo = await authProvider.getUserInfo();
      debugPrint('Updated user info: $userInfo');
      
      if (mounted) {
        setState(() {}); // Force rebuild with new data
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile image updated successfully')),
        );
      }
    } catch (e) {
      debugPrint('Error updating profile image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to update profile image')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getUserFriendlyError(String error) {
    error = error.toLowerCase();
    if (error.contains('network') || error.contains('internet') || error.contains('connection')) {
      return 'No internet connection. Please check your network settings.';
    } else if (error.contains('timeout')) {
      return 'Request timed out. Please try again.';
    } else if (error.contains('unauthorized') || error.contains('unauthenticated')) {
      return 'Session expired. Please sign in again.';
    } else if (error.contains('server')) {
      return 'Server error. Please try again later.';
    } else if (error.contains('not found')) {
      return 'User information not found.';
    }
    return 'An error occurred: $error';
  }
  
  void _showErrorSnackBar(String message, {VoidCallback? onRetry}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
        action: onRetry != null ? SnackBarAction(
          label: 'Retry',
          textColor: Colors.white,
          onPressed: onRetry,
        ) : null,
        duration: const Duration(seconds: 5),
      ),
    );
  }
  
  Widget _buildLoadingState() {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: _buildPremiumAppBar(),
      body: _buildSkeletonLoader(),
    );
  }
  
  Widget _buildSkeletonLoader() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Profile header skeleton
          _buildShimmerContainer(
            child: Column(
              children: [
                const CircleAvatar(radius: 50, backgroundColor: Colors.white),
                const SizedBox(height: 16),
                Container(height: 24, width: 150, decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(12),
                )),
                const SizedBox(height: 8),
                Container(height: 16, width: 200, decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(8),
                )),
              ],
            ),
          ),
          const SizedBox(height: 24),
          
          // User info card skeleton
          _buildShimmerContainer(
            child: Card(
              elevation: 8,
              shadowColor: primaryColor.withOpacity(0.1),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSkeletonListTile(),
                    const Divider(),
                    _buildSkeletonListTile(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Settings card skeleton
          _buildShimmerContainer(
            child: Card(
              elevation: 8,
              shadowColor: primaryColor.withOpacity(0.1),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: List.generate(6, (index) => Column(
                    children: [
                      _buildSkeletonListTile(),
                      if (index < 5) const Divider(),
                    ],
                  )),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildShimmerContainer({required Widget child}) {
    return AnimatedBuilder(
      animation: _fadeController,
      builder: (context, child) {
        return Opacity(
          opacity: 0.3 + (0.7 * (1 - _fadeAnimation.value)),
          child: child,
        );
      },
      child: child,
    );
  }
  
  Widget _buildSkeletonListTile() {
    return ListTile(
      leading: const CircleAvatar(radius: 20, backgroundColor: Colors.white),
      title: Container(height: 16, width: double.infinity, decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(8),
      )),
      subtitle: Container(height: 12, width: 100, decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(6),
      )),
      trailing: Container(height: 20, width: 20, decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(10),
      )),
    );
  }
  
  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Failed to load profile',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadUserInfo,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
            if (_error!.toLowerCase().contains('sign in')) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => const LoginScreen()),
                  );
                },
                child: const Text('Go to Login'),
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    // Show cached data immediately if available, otherwise show skeleton
    if (_cachedUserData == null) {
      return _buildLoadingState();
    }

    if (_error != null) {
      return _buildErrorState();
    }

    return _buildContent();
  }
  
  Widget _buildContent() {
    final authProvider = Provider.of<AuthProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    
    debugPrint('Building AccountScreen. isAuthenticated: ${authProvider.isAuthenticated}');
    debugPrint('User info: ${authProvider.userInfo}');
    
    if (!authProvider.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    
    // Get the user info from auth provider
    final userInfo = authProvider.userInfo;
    
    // Get the current user's ID from auth provider
    final currentUserId = userInfo?['id']?.toString();
    
    // First try to get from user info
    _profileImageUrl = userInfo?['profile_image'] ?? 
                     userInfo?['profile_photo'] ?? 
                     userInfo?['photo_url'] ?? 
                     userInfo?['photoUrl'];
    
    // If not found in user info, try to find in profile provider (only once)
    if (_profileImageUrl == null && currentUserId != null) {
      try {
        final currentUserProfile = profileProvider.profiles.firstWhere(
          (profile) => profile.id == currentUserId,
        );
        _profileImageUrl = currentUserProfile.photoUrl;
      } catch (e) {
        debugPrint('Error finding user profile: $e');
      }
    }
    
    debugPrint('Profile image URL: $_profileImageUrl');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: _buildPremiumAppBar(),
      body: RefreshIndicator(
        onRefresh: _loadUserInfo,
        color: primaryColor,
        backgroundColor: Colors.white,
        displacement: 20,
        strokeWidth: 3,
        triggerMode: RefreshIndicatorTriggerMode.anywhere,
        child: FutureBuilder<Map<String, dynamic>?>(
          future: _userInfoFuture,
          builder: (context, snapshot) {
            // Show cached data immediately, update when fresh data arrives
            final userData = snapshot.data ?? _cachedUserData ?? {};

            return FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Premium Profile Header
                      _buildPremiumProfileHeader(userData),

                      const SizedBox(height: 24),

                      // Premium User Info Card
                      _buildPremiumUserInfoCard(userData),

                      const SizedBox(height: 24),

                      // Premium Settings Card
                      _buildPremiumSettingsCard(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
  
  // Premium App Bar
  PreferredSizeWidget _buildPremiumAppBar() {
    return AppBar(
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.arrow_back_ios, size: 18),
        ),
        onPressed: () => Navigator.of(context).pop(),
        tooltip: 'Back',
      ),
      title: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          colors: [Colors.white, Colors.white70],
        ).createShader(bounds),
        child: const Text(
          'My Account',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      centerTitle: true,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [premiumGradientStart, premiumGradientEnd],
          ),
        ),
      ),
      elevation: 0,
      actions: [
        // Show refresh indicator when loading fresh data in background
        if (_isLoading && _cachedUserData != null)
          Container(
            margin: const EdgeInsets.only(right: 16),
            width: 20,
            height: 20,
            child: const CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
      ],
    );
  }
  
  // Premium Profile Header
  Widget _buildPremiumProfileHeader(Map<String, dynamic> userData) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 0),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFF8F9FF)],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withOpacity(0.15),
              blurRadius: 25,
              offset: const Offset(0, 12),
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Profile Image Section
            Container(
              width: double.infinity,
              alignment: Alignment.center,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [primaryColor.withOpacity(0.2), primaryColor.withOpacity(0.1)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withOpacity(0.3),
                          blurRadius: 25,
                          offset: const Offset(0, 10),
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 65,
                      backgroundColor: Colors.transparent,
                      child: CircleAvatar(
                        radius: 60,
                        backgroundColor: primaryColor.withOpacity(0.1),
                        backgroundImage: _profileImageUrl != null && _profileImageUrl!.isNotEmpty
                            ? NetworkImage(
                                _profileImageUrl!.startsWith('http')
                                    ? _profileImageUrl!
                                    : 'https://fuetime.com${_profileImageUrl!}',
                                headers: const {'Accept': 'image/*'},
                              )
                            : null,
                        child: _profileImageUrl == null || _profileImageUrl!.isEmpty
                            ? const Icon(
                                Icons.person,
                                size: 60,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 5,
                    bottom: 5,
                    child: GestureDetector(
                      onTap: _updateProfileImage,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [premiumGradientStart, premiumGradientEnd],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: primaryColor.withOpacity(0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // User Name Section
            Container(
              width: double.infinity,
              alignment: Alignment.center,
              child: ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [premiumGradientStart, premiumGradientEnd],
                ).createShader(bounds),
                child: Text(
                  userData['full_name'] ?? 'Guest',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            
            // Email Section
            if (userData['email'] != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                alignment: Alignment.center,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(
                      color: primaryColor.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    userData['email'],
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  
  // Premium User Info Card
  Widget _buildPremiumUserInfoCard(Map<String, dynamic> userData) {
    return Card(
      elevation: 12,
      shadowColor: primaryColor.withOpacity(0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFFAFBFF)],
          ),
        ),
        child: Column(
          children: [
            _buildPremiumListTile(
              icon: Icons.person_outline_rounded,
              title: 'Full Name',
              subtitle: userData['full_name'] ?? 'Not provided',
              onEdit: () => _showEditDialog(
                title: 'Edit Name',
                controller: _nameController,
                field: 'full_name',
                validator: (value) => Validators.validateName(value ?? ''),
                keyboardType: TextInputType.name,
              ),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            _buildPremiumListTile(
              icon: Icons.info_outline_rounded,
              title: 'Bio',
              subtitle: userData['bio']?.isNotEmpty == true 
                  ? userData['bio'] 
                  : 'No bio added yet',
              onEdit: () => _showEditDialog(
                title: 'Edit Bio',
                controller: _bioController,
                field: 'bio',
                maxLines: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildPremiumListTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onEdit,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [primaryColor.withOpacity(0.1), primaryColor.withOpacity(0.05)],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: primaryColor, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: textSecondary,
          fontSize: 14,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: primaryColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.edit_outlined,
          color: primaryColor,
          size: 18,
        ),
      ),
      onTap: onEdit,
    );
  }
  
  // Premium Settings Card
  Widget _buildPremiumSettingsCard() {
    return Card(
      elevation: 12,
      shadowColor: primaryColor.withOpacity(0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFFAFBFF)],
          ),
        ),
        child: Column(
          children: [
            // Account Section Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [premiumGradientStart, premiumGradientEnd],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.settings_outlined, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'ACCOUNT SETTINGS',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            
            _buildPremiumSettingsTile(
              icon: Icons.lock_outline_rounded,
              title: 'Change Password',
              subtitle: 'Update your account password',
              onTap: _showChangePasswordDialog,
            ),
            _buildDivider(),
            _buildPremiumSettingsTile(
              icon: Icons.bookmark_border_rounded,
              title: 'Saved Profiles',
              subtitle: 'Manage your saved contacts',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SavedUsersScreen()),
                );
              },
            ),
            
            // Support Section Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.support_agent_outlined, color: Colors.orange.shade600, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'SUPPORT & ABOUT',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            
            _buildPremiumSettingsTile(
              icon: Icons.help_outline_rounded,
              title: 'Help & Support',
              subtitle: 'Get help and contact support',
              onTap: () => _showUrlDialog(context, 'https://fuetime.com/help', 'Help & Support'),
            ),
            _buildDivider(),
            _buildPremiumSettingsTile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privacy Policy',
              subtitle: 'Read our privacy policy',
              onTap: () => _showUrlDialog(context, 'https://fuetime.com/privacy', 'Privacy Policy'),
            ),
            _buildDivider(),
            _buildPremiumSettingsTile(
              icon: Icons.description_outlined,
              title: 'Terms of Service',
              subtitle: 'View terms and conditions',
              onTap: () => _showUrlDialog(context, 'https://fuetime.com/terms', 'Terms of Service'),
            ),
            _buildDivider(),
            _buildPremiumSettingsTile(
              icon: Icons.info_outline_rounded,
              title: 'About App',
              subtitle: 'Version 1.0.0 (Beta)',
              onTap: () {},
            ),
            
            // Premium Logout Button
            Container(
              margin: const EdgeInsets.all(20),
              child: Material(
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _showLogoutDialog(context),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [errorColor.withOpacity(0.1), errorColor.withOpacity(0.05)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: errorColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: errorColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.logout_rounded, color: errorColor, size: 20),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Logout',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: errorColor,
                                ),
                              ),
                              Text(
                                'Sign out of your account',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: errorColor.withOpacity(0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios, color: errorColor, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildPremiumSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: primaryColor, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: textSecondary,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildDivider() {
    return Divider(
      height: 1,
      indent: 56,
      endIndent: 20,
      color: Colors.grey.shade200,
    );
  }

  Future<void> _showEditDialog({
    required String title,
    required TextEditingController controller,
    required String field,
    String? Function(String?)? validator,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? hintText,
  }) async {
    final formKey = GlobalKey<FormState>();
    final tempController = TextEditingController(text: controller.text);
    bool _isLoading = false;
    
    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        field == 'full_name' 
                          ? Icons.person_outline_rounded 
                          : Icons.edit_note_rounded,
                        color: Theme.of(context).colorScheme.onPrimary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
                
                // Form Content
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: tempController,
                          maxLines: maxLines,
                          keyboardType: keyboardType,
                          style: Theme.of(context).textTheme.bodyLarge,
                          decoration: InputDecoration(
                            hintText: hintText ?? 'Enter $title',
                            hintStyle: TextStyle(
                              color: Theme.of(context).hintColor.withOpacity(0.6),
                              fontSize: 15,
                            ),
                            prefixIcon: Icon(
                              field == 'full_name' 
                                ? Icons.person_outline_rounded 
                                : Icons.edit_note_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.5,
                              ),
                            ),
                            filled: true,
                            fillColor: Theme.of(context).colorScheme.surface,
                          ),
                          validator: validator,
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // Cancel Button
                            TextButton(
                              onPressed: _isLoading 
                                  ? null 
                                  : () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: Theme.of(context).dividerColor,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Text(
                                'CANCEL',
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: Theme.of(context).hintColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Save Button
                            ElevatedButton(
                              onPressed: _isLoading
                                  ? null
                                  : () async {
                                      if (formKey.currentState?.validate() == true) {
                                        try {
                                          setState(() => _isLoading = true);
                                          await _updateUserInfo(
                                              field, tempController.text.trim());
                                          if (mounted) {
                                            Navigator.pop(context);
                                          }
                                        } catch (e) {
                                          debugPrint('Error updating $field: $e');
                                        } finally {
                                          if (mounted) {
                                            setState(() => _isLoading = false);
                                          }
                                        }
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      'SAVE',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            letterSpacing: 0.5,
                                          ),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _updateUserInfo(String field, String value) async {
    try {
      setState(() => _isLoading = true);
      
      await ApiService().updateUserInfo({field: value});
      await _loadUserInfo();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully')),
        );
      }
    } catch (e) {
      debugPrint('Error updating $field: $e');
      if (mounted) {
        final errorMessage = _getUserFriendlyError(e.toString());
        _showErrorSnackBar(
          'Failed to update profile: $errorMessage',
          onRetry: () async {
            await _updateUserInfo(field, value);
          },
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a password';
    }
    
    if (value.length < 8) {
      return 'Password must be at least 8 characters long';
    }
    
    if (!value.contains(RegExp(r'[A-Z]'))) {
      return 'Password must contain at least one uppercase letter';
    }
    
    if (!value.contains(RegExp(r'[a-z]'))) {
      return 'Password must contain at least one lowercase letter';
    }
    
    if (!value.contains(RegExp(r'[0-9]'))) {
      return 'Password must contain at least one number';
    }
    
    if (!value.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) {
      return 'Password must contain at least one special character';
    }
    
    return null;
  }

  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? errorMessage;
    bool _obscureCurrentPassword = true;
    bool _obscureNewPassword = true;
    bool _obscureConfirmPassword = true;
    bool _isLoading = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        color: Theme.of(context).colorScheme.onPrimary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Change Password',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
                
                // Form Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.red.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      errorMessage!,
                                      style: TextStyle(
                                        color: Colors.red.shade700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          
                          // Current Password Field
                          Text(
                            'Current Password',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: currentPasswordController,
                            obscureText: _obscureCurrentPassword,
                            style: Theme.of(context).textTheme.bodyLarge,
                            decoration: InputDecoration(
                              hintText: 'Enter your current password',
                              hintStyle: TextStyle(
                                color: Theme.of(context).hintColor.withOpacity(0.6),
                                fontSize: 15,
                              ),
                              prefixIcon: Icon(
                                Icons.lock_outline_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureCurrentPassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: Theme.of(context).hintColor.withOpacity(0.6),
                                ),
                                onPressed: () => setState(() {
                                  _obscureCurrentPassword = !_obscureCurrentPassword;
                                }),
                              ),
                              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Theme.of(context).dividerColor,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Theme.of(context).dividerColor,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 1.5,
                                ),
                              ),
                              filled: true,
                              fillColor: Theme.of(context).colorScheme.surface,
                            ),
                            validator: (value) => value?.isEmpty ?? true 
                                ? 'Please enter your current password' 
                                : null,
                          ),
                          const SizedBox(height: 16),
                          
                          // New Password Field
                          Text(
                            'New Password',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: newPasswordController,
                            obscureText: _obscureNewPassword,
                            style: Theme.of(context).textTheme.bodyLarge,
                            decoration: InputDecoration(
                              hintText: 'Create a new password',
                              hintStyle: TextStyle(
                                color: Theme.of(context).hintColor.withOpacity(0.6),
                                fontSize: 15,
                              ),
                              prefixIcon: Icon(
                                Icons.lock_reset_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureNewPassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: Theme.of(context).hintColor.withOpacity(0.6),
                                ),
                                onPressed: () => setState(() {
                                  _obscureNewPassword = !_obscureNewPassword;
                                }),
                              ),
                              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Theme.of(context).dividerColor,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Theme.of(context).dividerColor,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 1.5,
                                ),
                              ),
                              filled: true,
                              fillColor: Theme.of(context).colorScheme.surface,
                            ),
                            validator: _validatePassword,
                            onChanged: (_) {
                              if (errorMessage != null) {
                                setState(() => errorMessage = null);
                              }
                            },
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(left: 8.0, bottom: 10),
                            child: Text(
                              '• At least 8 characters\n• Uppercase & lowercase letters\n• At least one number\n• At least one special character (!@#\$%^&*)',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).hintColor,
                                height: 1.4,
                              ),
                            ),
                          ),
                          
                          // Confirm New Password Field
                          const SizedBox(height: 8),
                          Text(
                            'Confirm New Password',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: confirmPasswordController,
                            obscureText: _obscureConfirmPassword,
                            style: Theme.of(context).textTheme.bodyLarge,
                            decoration: InputDecoration(
                              hintText: 'Confirm your new password',
                              hintStyle: TextStyle(
                                color: Theme.of(context).hintColor.withOpacity(0.6),
                                fontSize: 15,
                              ),
                            prefixIcon: Icon(
                              Icons.lock_clock_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: Theme.of(context).hintColor.withOpacity(0.6),
                              ),
                              onPressed: () => setState(() {
                                _obscureConfirmPassword = !_obscureConfirmPassword;
                              }),
                            ),
                            contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.5,
                              ),
                            ),
                            filled: true,
                            fillColor: Theme.of(context).colorScheme.surface,
                          ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please confirm your new password';
                              }
                              if (value != newPasswordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                        ),
                        
                        // Buttons
                        const SizedBox(height: 24),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final buttonWidth = (constraints.maxWidth - 16) / 2.5; // 16 is for the gap between buttons
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Cancel Button
                                SizedBox(
                                  width: buttonWidth,
                                  height: 50,
                                  child: TextButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () => Navigator.pop(context),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: BorderSide(
                                          color: Theme.of(context).dividerColor,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'CANCEL',
                                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                              color: Theme.of(context).hintColor,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                              letterSpacing: 0.5,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                
                                // Update Password Button
                                SizedBox(
                                  width: buttonWidth * 1.5, // Give more width to the update button
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () async {
                                            // Clear any previous error messages
                                            setState(() => errorMessage = null);
                                            
                                            if (formKey.currentState?.validate() == true) {
                                              try {
                                                setState(() => _isLoading = true);
                                                final authProvider = context.read<AuthProvider>();
                                                
                                                await authProvider.changePassword(
                                                  currentPasswordController.text,
                                                  newPasswordController.text,
                                                );
                                                
                                                if (mounted) {
                                                  Navigator.pop(context);
                                                  if (!context.mounted) return;
                                                  
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(
                                                      content: const Text('Password updated successfully'),
                                                      backgroundColor: Colors.green.shade600,
                                                      behavior: SnackBarBehavior.floating,
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              } catch (e) {
                                                debugPrint('Error changing password: $e');
                                                if (mounted) {
                                                  String errorMsg = 'Failed to update password';
                                                  
                                                  if (e.toString().contains('Incorrect current password')) {
                                                    errorMsg = 'Incorrect current password';
                                                  } else if (e.toString().contains('network')) {
                                                    errorMsg = 'Network error. Please check your connection.';
                                                  } else if (e.toString().contains('uppercase')) {
                                                    errorMsg = 'Password must contain at least one uppercase letter';
                                                  } else if (e.toString().contains('special character')) {
                                                    errorMsg = 'Password must contain at least one special character';
                                                  }
                                                  
                                                  setState(() {
                                                    errorMessage = errorMsg;
                                                  });
                                                }
                                              } finally {
                                                if (mounted) {
                                                  setState(() => _isLoading = false);
                                                }
                                              }
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Theme.of(context).colorScheme.primary,
                                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      elevation: 2,
                                      shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                                    ),
                                    child: _isLoading
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.lock_reset_rounded, size: 18),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'UPDATE',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelLarge
                                                      ?.copyWith(
                                                        color: Colors.white,
                                                        fontWeight: FontWeight.w600,
                                                        fontSize: 14,
                                                        letterSpacing: 0.5,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    bool _isLoggingOut = false;
    
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent dismissing during logout
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 30,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with gradient background
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        errorColor,
                        errorColor.withOpacity(0.8),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Logout',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'End your session',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Content
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 48,
                        color: Colors.orange.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Are you sure you want to logout?',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You will need to sign in again to access your account.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      
                      // Action Buttons
                      Row(
                        children: [
                          // Cancel Button
                          Expanded(
                            child: TextButton(
                              onPressed: _isLoggingOut 
                                  ? null 
                                  : () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: Theme.of(context).dividerColor,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Text(
                                'CANCEL',
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Logout Button
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isLoggingOut
                                  ? null
                                  : () async {
                                      setState(() => _isLoggingOut = true);
                                      
                                      try {
                                        // Fast logout - clear data immediately
                                        await _performFastLogout();
                                        
                                        if (mounted) {
                                          // Navigate to login screen immediately using GoRouter
                                          // GoRouter will handle clearing the navigation stack
                                          context.go('/login');
                                        }
                                      } catch (e) {
                                        debugPrint('Logout error: $e');
                                        if (mounted) {
                                          setState(() => _isLoggingOut = false);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Logout failed: ${e.toString()}'),
                                              backgroundColor: errorColor,
                                            ),
                                          );
                                        }
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: errorColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                                shadowColor: errorColor.withOpacity(0.3),
                              ),
                              child: _isLoggingOut
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.logout_rounded, size: 18),
                                        const SizedBox(width: 8),
                                        Text(
                                          'LOGOUT',
                                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  // Fast logout implementation
  Future<void> _performFastLogout() async {
    try {
      // Clear authentication data immediately for fast logout
      final authProvider = context.read<AuthProvider>();
      
      // Perform logout operations in parallel for speed
      await Future.wait([
        authProvider.logout(), // This clears SharedPreferences
        _clearLocalData(), // Clear any additional local data
      ]);
      
      debugPrint('Fast logout completed successfully');
    } catch (e) {
      debugPrint('Error during fast logout: $e');
      rethrow;
    }
  }
  
  // Clear additional local data if needed
  Future<void> _clearLocalData() async {
    try {
      // Clear any cached data, temporary files, etc.
      // This can be expanded based on what local data needs to be cleared
      
      // Reset any local state variables
      if (mounted) {
        setState(() {
          _profileImageUrl = null;
          _userInfoFuture = null;
          _nameController.clear();
          _bioController.clear();
        });
      }
      
      debugPrint('Local data cleared successfully');
    } catch (e) {
      debugPrint('Error clearing local data: $e');
      // Don't rethrow here as this is not critical for logout
    }
  }
}
