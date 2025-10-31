import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/profile.dart';
import '../providers/profile_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/profile_card.dart';
import '../widgets/profile_list.dart'; // Assuming this is the correct import for ProfileList
import 'package:fuetime_app/screens/account/account_screen.dart';
import 'package:fuetime_app/screens/wallet/wallet_screen.dart' as wallet;
import 'package:fuetime_app/screens/new_user_profile_screen.dart';
import 'package:fuetime_app/screens/auth/login_screen.dart';
import 'package:fuetime_app/screens/chat/chat_list_screen.dart'; // For ChatListScreen
import 'package:fuetime_app/providers/chat_provider.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/utils/back_button_handler.dart';
import 'package:fuetime_app/screens/nearby_screen.dart';
import 'package:fuetime_app/screens/profile_management_screen.dart';
import 'package:fuetime_app/screens/jobs/job_list_screen.dart';
import 'package:fuetime_app/models/job_posting.dart';
import 'package:fuetime_app/widgets/error_display.dart';
import '../constants/app_colors.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;
  
  // ChatState is now provided by the global provider
  int _currentIndex = 0;
  static const int _homeIndex = 0;
  static const int _nearbyIndex = 1;
  static const int _jobsIndex = 2;
  static const int _profileIndex = 3;
  static const int _walletIndex = 4;
  static const int _accountIndex = 5;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  bool _isSearchLoading = false;
  List<Profile> _searchResults = [];
  String? _selectedCategory;
  
  // Animated typing text variables
  Timer? _typingTimer;
  String _currentTypingText = '';
  int _currentProfessionIndex = 0;
  int _currentCharIndex = 0;
  bool _isDeleting = false;
  
  final List<String> _professions = [
    'Electronics',
    'Plumber',
    'Software Developer',
    'Designer',
    'Driver',
    'Web Developer',
    'Mobile App Developer',
    'UI/UX Designer',
    'Data Scientist',
    'DevOps Engineer',
    'Cloud Architect',
    'Full Stack Developer',
    'Frontend Developer',
    'Backend Developer',
    'AI/ML Engineer',
    'Cybersecurity Expert',
    'Database Administrator',
    'Network Engineer',
    'QA Engineer',
    'Product Manager',
  ];
  
  final List<String> categories = [
    'All',
    'Electrician',
    'Plumber',
    'Welder',
    'Carpenter',
    'Driver',
    'Helper',
    'Web Developer',
    'Software Developer',
    'Logo Design',
    'Engineer',
    'AI Developer',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialProfiles();
      // Preload conversations in background for faster chat access
      _preloadConversations();
      
      // Initialize job posting provider
      if (mounted) {
        final jobProvider = context.read<JobPostingProvider>();
        jobProvider.loadJobPostings(refresh: true);
      }
    });
    _scrollController.addListener(_onScroll);
    _startTypingAnimation();
  }
  
  void _startTypingAnimation() {
    _typingTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      
      setState(() {
        final currentProfession = _professions[_currentProfessionIndex];
        
        if (!_isDeleting) {
          // Typing forward
          if (_currentCharIndex < currentProfession.length) {
            _currentTypingText = currentProfession.substring(0, _currentCharIndex + 1);
            _currentCharIndex++;
          } else {
            // Pause at the end before deleting
            if (_currentCharIndex == currentProfession.length) {
              _currentCharIndex++;
              timer.cancel();
              Future.delayed(const Duration(milliseconds: 2000), () {
                if (mounted) {
                  _isDeleting = true;
                  _startTypingAnimation();
                }
              });
            }
          }
        } else {
          // Deleting backward
          if (_currentCharIndex > 0) {
            _currentCharIndex--;
            _currentTypingText = currentProfession.substring(0, _currentCharIndex);
          } else {
            // Move to next profession
            _isDeleting = false;
            _currentProfessionIndex = (_currentProfessionIndex + 1) % _professions.length;
            timer.cancel();
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                _startTypingAnimation();
              }
            });
          }
        }
      });
    });
  }

  Future<void> _preloadConversations() async {
    try {
      // Load conversations in background without blocking UI
      final chatProvider = context.read<ChatProvider>();
      if (chatProvider.conversations.isEmpty && !chatProvider.isLoading) {
        chatProvider.loadConversations();
      }
    } catch (e) {
      // Silently handle errors in background preloading
      debugPrint('Error preloading conversations: $e');
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _typingTimer?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialProfiles() async {
    try {
      print('=== LOADING INITIAL PROFILES ===');
      final authProvider = context.read<AuthProvider>();
      final isAuthenticated = authProvider.isAuthenticated;
      
      print('User authenticated: $isAuthenticated');
      
      if (isAuthenticated) {
        // If user is authenticated, load profiles with authentication
        print('Loading profiles with authentication...');
        await context.read<ProfileProvider>().loadProfiles(
          refresh: true,
          requireAuth: true,
          debug: true,
        );
        print('Profiles loaded with authentication');
      } else {
        // If not authenticated, load public profiles
        print('Loading public profiles...');
        await context.read<ProfileProvider>().loadProfiles(
          refresh: true,
          requireAuth: false,
          debug: true,
        );
        print('Public profiles loaded');
      }
      print('=== FINISHED LOADING PROFILES ===');
    } catch (e, stackTrace) {
      print('Error in _loadInitialProfiles: $e');
      print('Stack trace: $stackTrace');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading profiles: ${e.toString()}'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _refresh() async {
    final authProvider = context.read<AuthProvider>();
    final isAuthenticated = authProvider.isAuthenticated;
    
    if (isAuthenticated) {
      await context.read<ProfileProvider>().loadProfiles(
        refresh: true,
        requireAuth: true,
      );
    } else {
      await context.read<ProfileProvider>().loadProfiles(
        refresh: true,
        requireAuth: false,
      );
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    final profileProvider = context.read<ProfileProvider>();
    final isAuthenticated = context.read<AuthProvider>().isAuthenticated;
    
    if (currentScroll >= (maxScroll * 0.9) && !profileProvider.isLoading) {
      profileProvider.loadProfiles(
        refresh: false,
        requireAuth: isAuthenticated,
      );
    }
  }

  // Debounce timer for search
  Timer? _debounceTimer;
  

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
        _isSearchLoading = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _isSearchLoading = true;
    });

    try {
      // Add a small delay to prevent excessive API calls while typing
      await Future.delayed(const Duration(milliseconds: 300));
      
      // If the query was cleared while we were waiting, bail out
      if (_searchController.text.isEmpty) {
        if (mounted) {
          setState(() {
            _isSearching = false;
            _searchResults = [];
            _isSearchLoading = false;
          });
        }
        return;
      }
      
      if (!mounted) return;
      
      final profileProvider = context.read<ProfileProvider>();
      final queryLower = query.toLowerCase();
      
      // Perform local search
      final results = profileProvider.profiles.where((profile) {
        return profile.fullName.toLowerCase().contains(queryLower) ||
               (profile.displayProfession?.toLowerCase().contains(queryLower) ?? false) ||
               (profile.bio?.toLowerCase().contains(queryLower) ?? false);
      }).toList();
      
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearchLoading = false;
        });
        
        if (results.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No results found'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearchLoading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error performing search'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSearchLoading = false;
        });
      }
    }
  }

  // Removed _onWillPop in favor of the utility function

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final profileProvider = context.watch<ProfileProvider>();
    final profiles = _isSearching ? _searchResults : profileProvider.profiles;
    final bool isLoading = profileProvider.isLoading;
    
    return WillPopScope(
      onWillPop: () => BackButtonHandler.onWillPop(context),
      child: Scaffold(
        appBar: AppBar(
          title: _currentIndex == 0
              ? Row(
                  children: [
                    // Logo in circle
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      height: 40,
                      width: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/Flogo.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    // Search bar
                    Expanded(
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: _searchController.text.isEmpty 
                                ? 'Search $_currentTypingText${_isDeleting ? '' : '|'}'
                                : 'Search professionals...',
                            hintStyle: TextStyle(
                              color: Theme.of(context).hintColor.withOpacity(0.7),
                              fontSize: 14,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              size: 20,
                              color: Theme.of(context).hintColor.withOpacity(0.7),
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                            isDense: true,
                            suffixIcon: _isSearchLoading
                                ? Padding(
                                    padding: const EdgeInsets.only(right: 12.0),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Theme.of(context).primaryColor,
                                        ),
                                      ),
                                    ),
                                  )
                                : _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(
                                          Icons.close,
                                          size: 18,
                                          color: Theme.of(context).hintColor.withOpacity(0.7),
                                        ),
                                        padding: const EdgeInsets.only(right: 8),
                                        constraints: const BoxConstraints(),
                                        onPressed: () {
                                          _searchController.clear();
                                          _performSearch('');
                                          // Remove focus from the search field
                                          FocusScope.of(context).unfocus();
                                        },
                                        tooltip: 'Clear search',
                                      )
                                    : null,
                          ),
                          onChanged: _performSearch,
                          onSubmitted: _performSearch,
                          style: const TextStyle(fontSize: 14),
                          cursorColor: Theme.of(context).primaryColor,
                        ),
                      ),
                    ),
                    // Chat icon with unread count
                    Consumer<ChatProvider>(
                      builder: (context, chatProvider, _) {
                        final unreadCount = chatProvider.totalUnreadCount;
                        return Container(
                          width: 40,
                          height: 40,
                          margin: const EdgeInsets.only(left: 4),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chat_bubble_outline, size: 24, color: Colors.white),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () async {
                                  // Navigate immediately for instant response
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const ChatListScreen(),
                                      // Use faster page transition
                                      settings: const RouteSettings(
                                        arguments: {'fastTransition': true},
                                      ),
                                    ),
                                  );
                                  
                                  // Only refresh if needed (not every time)
                                  if (mounted) {
                                    final chatProvider = context.read<ChatProvider>();
                                    // Only refresh if data is stale or there was an error
                                    if (chatProvider.errorMessage != null || 
                                        (chatProvider.lastLoadTime != null && 
                                         DateTime.now().difference(chatProvider.lastLoadTime!) > 
                                         const Duration(minutes: 1))) {
                                      chatProvider.loadConversations();
                                    }
                                  }
                                },
                                tooltip: 'Messages',
                              ),
                              // Unread message badge
                              if (unreadCount > 0)
                                Positioned(
                                  right: 4,
                                  top: 4,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 16,
                                      minHeight: 16,
                                    ),
                                    child: Text(
                                      unreadCount > 9 ? '9+' : unreadCount.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                )
              : ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    colors: [Colors.white, Colors.white70],
                  ).createShader(bounds),
                  child: Text(
                    _currentIndex == 1
                        ? 'Nearby'
                        : _currentIndex == 2
                            ? 'Jobs'
                            : _currentIndex == 3
                                ? 'Profile'
                                : _currentIndex == 4
                                    ? 'Wallet'
                                    : 'My Account',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
          automaticallyImplyLeading: false,
          titleSpacing: 16,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.premiumGradientStart, AppColors.premiumGradientEnd],
              ),
            ),
          ),
          elevation: 0,
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            try {
              // Clear search if active
              if (_isSearching) {
                _searchController.clear();
                setState(() {
                  _isSearching = false;
                  _searchResults = [];
                  _isSearchLoading = false;
                });
              }
              
              // Reset category filter
              setState(() {
                _selectedCategory = null;
              });
              
              // Reload profiles
              await _loadInitialProfiles();
              
              // Reload chat conversations
              context.read<ChatProvider>().loadConversations();
              
              // Show success message
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Refreshed successfully'),
                    duration: Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Refresh failed: ${e.toString()}'),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
          },
          color: Theme.of(context).primaryColor,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // Category filter chips
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final category = categories[index];
                    final isSelected = _selectedCategory == category || (_selectedCategory == null && category == 'All');

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3.0),
                      child: FilterChip(
                        label: Text(
                          category,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            _selectedCategory = selected ? category : null;
                            if (_selectedCategory == 'All') {
                              _selectedCategory = null;
                            }
                            _applyCategoryFilter();
                          });
                        },
                        backgroundColor: Theme.of(context).cardColor,
                        selectedColor: Theme.of(context).primaryColor.withOpacity(0.15),
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                          side: BorderSide(
                            color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.1),
                            width: 1,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Main content
              _buildBody(
                _filterProfilesByCategory(profiles),
                isLoading,
                profileProvider.error,
                isSearching: _isSearching,
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Theme.of(context).colorScheme.surface,
                Theme.of(context).colorScheme.surface.withOpacity(0.95),
              ],
              stops: const [0.0, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, -4),
                spreadRadius: -2,
              ),
              BoxShadow(
                color: Theme.of(context).shadowColor.withOpacity(0.08),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          height: 80,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Home
              _buildNavBarItem(Icons.home_outlined, 'Home', _homeIndex),

              // Nearby
              _buildNavBarItem(Icons.location_on_outlined, 'Nearby', _nearbyIndex),

              // Jobs
              _buildNavBarItem(Icons.work_outline, 'Jobs', _jobsIndex),

              // Profile (Center with special styling)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _onItemTapped(_profileIndex),
                  borderRadius: BorderRadius.circular(16),
                  splashColor: Theme.of(context).primaryColor.withOpacity(0.15),
                  highlightColor: Theme.of(context).primaryColor.withOpacity(0.08),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _currentIndex == _profileIndex
                            ? [
                                Theme.of(context).primaryColor,
                                Theme.of(context).primaryColor.withOpacity(0.8),
                              ]
                            : [
                                Theme.of(context).colorScheme.surface,
                                Theme.of(context).colorScheme.surface.withOpacity(0.9),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: _currentIndex == _profileIndex
                          ? [
                              BoxShadow(
                                color: Theme.of(context).primaryColor.withOpacity(0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Profile icon container with consistent dimensions
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _currentIndex == _profileIndex
                                  ? Colors.white.withOpacity(0.8)
                                  : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                              width: _currentIndex == _profileIndex ? 2 : 1.5,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 16,
                              height: 16,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(
                                  Icons.person_outline,
                                  color: _currentIndex == _profileIndex
                                      ? Colors.white.withOpacity(0.9)
                                      : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                  size: 14,
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Profile',
                          style: TextStyle(
                            color: _currentIndex == _profileIndex
                                ? Colors.white.withOpacity(0.95)
                                : Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                            fontSize: 10,
                            fontWeight: _currentIndex == _profileIndex ? FontWeight.w700 : FontWeight.w500,
                            height: 1.1,
                            letterSpacing: 0.3,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Wallet
              _buildNavBarItem(Icons.account_balance_wallet_outlined, 'Wallet', _walletIndex),

              // Account
              _buildNavBarItem(Icons.account_circle_outlined, 'Account', _accountIndex),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onItemTapped(int index) async {
    if (_currentIndex == index) return;
    
    setState(() {
      _currentIndex = index;
    });
    
    // Handle jobs tab
    if (index == _jobsIndex) {
      if (!mounted) return;
      
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final isAuthenticated = await authProvider.checkAuthStatus();
      
      if (!isAuthenticated) {
        final result = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (context) => const LoginScreen(),
            fullscreenDialog: true,
          ),
        );
        
        if (result == true && mounted) {
          // If login was successful, navigate to jobs screen
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const JobListScreen()),
          );
        }
      } else if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const JobListScreen()),
        );
      }
      
      // Reset the index to home
      if (mounted) {
        setState(() {
          _currentIndex = _homeIndex;
        });
      }
      return;
    }
    
    // Handle profile navigation
    if (index == _profileIndex) {
      // Show profile options
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final isAuthenticated = await authProvider.checkAuthStatus();
      
      if (!mounted) return;
      
      if (!isAuthenticated) {
        // Show login screen if not authenticated
        await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
        // Reset to home
        if (mounted) {
          setState(() {
            _currentIndex = _homeIndex;
          });
        }
        return;
      }
      
      // Show profile options modal
      _showProfileOptions();
      // Reset to home after showing modal
      if (mounted) {
        setState(() {
          _currentIndex = _homeIndex;
        });
      }
      return;
    }
    
    // Handle wallet tab
    if (index == _walletIndex) {
      await _handleNavigationTabTap(_walletIndex);
      // Reset to home
      if (mounted) {
        setState(() {
          _currentIndex = _homeIndex;
        });
      }
      return;
    }
    
    // Handle account tab
    if (index == _accountIndex) {
      await _handleNavigationTabTap(_accountIndex);
      // Reset to home
      if (mounted) {
        setState(() {
          _currentIndex = _homeIndex;
        });
      }
      return;
    }
    
    // Handle nearby tab
    if (index == _nearbyIndex) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const NearbyScreen()),
      );
      // Reset to home
      if (mounted) {
        setState(() {
          _currentIndex = _homeIndex;
        });
      }
      return;
    }
    
    // For home tab, just update the index
    if (index == _homeIndex) {
      setState(() {
        _currentIndex = _homeIndex;
      });
    }
  }

  void _showProfileOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Profile Options',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: Icon(
                  Icons.visibility,
                  color: Theme.of(context).primaryColor,
                ),
                title: const Text('View Profile'),
                subtitle: const Text('See how others view your profile'),
                onTap: () {
                  Navigator.pop(context);
                  _navigateToViewProfile();
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.edit,
                  color: Theme.of(context).primaryColor,
                ),
                title: const Text('Manage Profile'),
                subtitle: const Text('Edit your profile information'),
                onTap: () {
                  Navigator.pop(context);
                  _navigateToManageProfile();
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  Future<void> _navigateToViewProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id');
      
      if (userId == null) {
        throw Exception('User ID not found');
      }
      
      final apiService = ApiService();
      final response = await apiService.getUserProfile(userId);
      
      if (response.isEmpty) {
        throw Exception('No profile data received');
      }
      
      if (!mounted) return;
      
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) {
          final userInfo = response;
          return NewUserProfileScreen(
            profile: Profile(
              id: userInfo['id']?.toString() ?? '',
              username: userInfo['username']?.toString() ?? '',
              fullName: userInfo['name']?.toString() ?? 'My Profile',
              email: userInfo['email']?.toString() ?? '',
              userType: userInfo['user_type'] != null 
                  ? userInfo['user_type'].toString().toLowerCase() 
                  : 'user',
              profession: userInfo['profession']?.toString(),
              bio: userInfo['bio']?.toString(),
              photoUrl: userInfo['photo_url']?.toString() ?? 
                        userInfo['photo']?.toString() ??
                        userInfo['profile_pic']?.toString(),
              averageRating: (userInfo['average_rating'] as num?)?.toDouble() ?? 0.0,
              totalReviews: (userInfo['total_reviews'] as num?)?.toInt() ?? 0,
              isOnline: userInfo['is_online'] == true,
              location: userInfo['location']?.toString(),
              currentLocation: userInfo['current_location']?.toString(),
              education: userInfo['education']?.toString(),
              experience: userInfo['experience']?.toString(),
              hourlyRate: (userInfo['hourly_rate'] as num?)?.toDouble(),
              rateType: userInfo['rate_type']?.toString() ?? 'hourly',
              skills: userInfo['skills']?.toString(),
              workExperience: userInfo['work_experience'] is List 
                  ? List<String>.from(userInfo['work_experience'])
                  : null,
              phoneNumber: userInfo['phone_number']?.toString() ?? 
                         userInfo['phone']?.toString(),
              dateOfBirth: userInfo['date_of_birth'] != null 
                  ? DateTime.tryParse(userInfo['date_of_birth'].toString()) 
                  : null,
              profileViews: (userInfo['profile_views'] as num?)?.toInt() ?? 0,
              paymentType: userInfo['payment_type']?.toString(),
              paymentCharge: (userInfo['payment_charge'] as num?)?.toDouble(),
              latitude: (userInfo['latitude'] as num?)?.toDouble(),
              longitude: (userInfo['longitude'] as num?)?.toDouble(),
            ),
            isCurrentUser: true,
          );
        }),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading profile: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _navigateToManageProfile() async {
    try {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => const ProfileManagementScreen(),
        ),
      );
      
      // Only refresh if changes were actually saved (result == true)
      if (result == true && mounted) {
        final authProvider = context.read<AuthProvider>();
        await authProvider.getUserInfo();
        // Note: Success message is already shown by the profile management screen
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening profile management: ${e.toString()}')),
        );
      }
    }
  }
  
  // Filter profiles by selected category and tab
  List<Profile> _filterProfilesByCategory(List<Profile> profiles) {
    // First filter out client and admin users
    List<Profile> filteredProfiles = profiles.where((profile) => 
      profile.userType != 'client' && profile.userType != 'admin'
    ).toList();
    
    // Apply category filter if any
    if (_selectedCategory != null && _selectedCategory!.isNotEmpty && _selectedCategory != 'All') {
      final category = _selectedCategory!.toLowerCase();
      filteredProfiles = filteredProfiles.where((profile) {
        final profession = profile.profession?.toLowerCase() ?? '';
        final skills = profile.skills?.toLowerCase() ?? '';
        
        return profession.contains(category) || 
               skills.contains(category) ||
               (category == 'web developer' && profession.contains('web')) ||
               (category == 'software developer' && 
                (profession.contains('software') || profession.contains('developer')));
      }).toList();
    }
    
    // If on Nearby tab, filter by distance
    if (_currentIndex == 1) {
      // Get current user's location if available
      final currentUser = context.read<AuthProvider>().userInfo;
      final currentLat = currentUser?['latitude'] as double?;
      final currentLng = currentUser?['longitude'] as double?;
      
      if (currentLat != null && currentLng != null) {
        filteredProfiles = filteredProfiles.where((profile) {
          if (profile.latitude == null || profile.longitude == null) return false;
          
          // Calculate distance in kilometers (simplified calculation)
          final double distance = _calculateDistance(
            currentLat, 
            currentLng, 
            profile.latitude!, 
            profile.longitude!
          );
          
          // Show users within 10km radius (adjust as needed)
          return distance <= 10.0;
        }).toList();
      }
    }
    
    return filteredProfiles;
  }
  
  // Calculate distance between two coordinates using Haversine formula
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const int earthRadius = 6371; // Radius of the earth in km
    
    double dLat = _toRadians(lat2 - lat1);
    double dLon = _toRadians(lon2 - lon1);
    
    double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
        sin(dLon / 2) * sin(dLon / 2);
        
    double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c; // Distance in km
  }
  
  // Convert degrees to radians
  double _toRadians(double degree) {
    return degree * (pi / 180);
  }
  
  // Apply category filter and update the UI
  void _applyCategoryFilter() {
    setState(() {
      // The actual filtering is done in the build method
    });
  }

  Future<void> _handleNavigationTabTap(int index) async {
    if (!mounted) return;
    final context = this.context;
    
    switch (index) {
      case 4: // Wallet tab
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final isAuthenticated = await authProvider.checkAuthStatus();
        
        if (!mounted) return;
        
        if (!isAuthenticated) {
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (context) => const LoginScreen()),
          );
          
          if (!mounted) return;
          
          // After login, check if we should still navigate to wallet
          if (result == true && authProvider.isAuthenticated) {
            if (!mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const wallet.WalletScreen()),
            );
          }
          return;
        }
        
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const wallet.WalletScreen()),
        );
        break;
        
      case 5: // Account tab
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        
        try {
          // First check auth status to ensure we have the latest state
          final isAuthenticated = await authProvider.checkAuthStatus();
          
          if (!mounted) return;
          
          if (isAuthenticated) {
            // Navigate to AccountScreen normally to maintain back stack
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AccountScreen()),
            );
            return;
          } 
          
          // If not authenticated, navigate to login with a callback
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => const LoginScreen(),
              fullscreenDialog: true,
            ),
          );
          
          if (!mounted) return;
          
          // If login was successful, navigate to account screen
          if (result == true) {
            // Give auth state a moment to update
            await Future.delayed(const Duration(milliseconds: 100));
            
            if (!mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AccountScreen()),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error accessing account: ${e.toString()}')),
            );
          }
        }
        break;
    }
  }

  Widget _buildNavBarItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;
    final color = isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.7);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Feedback.forTap(context);
          _onItemTapped(index);
        },
        borderRadius: BorderRadius.circular(12),
        splashColor: Theme.of(context).primaryColor.withOpacity(0.1),
        highlightColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: isSelected 
                ? Theme.of(context).primaryColor.withOpacity(0.1) 
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: color,
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  height: 1.1,
                  letterSpacing: 0.3,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Method to build the main content body
  Widget _buildBody(
    List<Profile> profiles,
    bool isLoading,
    String? error, {
    bool isSearching = false,
  }) {
    final currentProfiles = _isSearching ? _searchResults : profiles;
    // If we're on the profile tab (index 3), show the profile section
    if (_currentIndex == 3) {
      return _buildProfileSection();
    }

    if (isLoading && profiles.isEmpty && !isSearching) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null && profiles.isEmpty && !isSearching) {
      return ErrorDisplay(
        message: error,
        onRetry: _refresh,
      );
    }

    if (currentProfiles.isEmpty) {
      return Center(
        child: Text(
          isSearching ? 'No profiles match your search.' : 'No profiles found.',
        ),
      );
    }

    // Show loading indicator if loading and no profiles
    if ((_isSearchLoading && _isSearching) || (isLoading && currentProfiles.isEmpty)) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
              ),
            ),
            SizedBox(height: 16),
            Text('Loading...'),
          ],
        ),
      );
    }

    // Show error message if there's an error and no profiles
    if (error != null && error.isNotEmpty && currentProfiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            _getUserFriendlyError(error),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red, fontSize: 16),
          ),
        ),
      );
    }

    // Handle search results
    if (_isSearching) {
      if (_searchResults.isEmpty) {
        return const Center(
          child: Text('No results found', style: TextStyle(fontSize: 16)),
        );
      }
      return Column(
        children: [
          ..._searchResults.map((profile) => ProfileCard(
            key: ValueKey('profile_${profile.id}'),
            profile: profile,
            showDistance: false,
          )).toList(),
          if (_isSearchLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          // Add bottom padding for navigation bar
          const SizedBox(height: 90),
        ],
      );
    }

    // Handle empty profiles list
    if (currentProfiles.isEmpty) {
      return const Center(
        child: Text('No profiles available', style: TextStyle(fontSize: 16)),
      );
    }

    // Show filtered profiles based on current category
    final filteredProfiles = _filterProfilesByCategory(currentProfiles);

    // Return individual profile cards instead of ProfileList to avoid nested ListView
    return Column(
      children: [
        ...filteredProfiles.map((profile) => ProfileCard(
          key: ValueKey('profile_${profile.id}'),
          profile: profile,
          showDistance: false,
        )).toList(),
        if (isLoading && !_isSearching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16.0),
            child: Center(child: CircularProgressIndicator()),
          ),
        // Add bottom padding for navigation bar
        const SizedBox(height: 90),
      ],
    );
  }

  Widget _buildProfileSection() {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.userInfo;
    final profileProvider = context.watch<ProfileProvider>();
    
    // Get current user's profile
    Profile? currentUserProfile;
    try {
      currentUserProfile = profileProvider.profiles.firstWhere(
        (profile) => profile.id == user?['id']?.toString(),
      );
    } catch (e) {
      debugPrint('Error finding user profile: $e');
    }

    return RefreshIndicator(
      onRefresh: () async {
        await authProvider.getUserInfo();
        await profileProvider.loadProfiles(refresh: true);
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Profile Header
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).primaryColor,
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: user?['profile_image'] != null
                                ? Image.network(
                                    user!['profile_image'],
                                    width: 116,
                                    height: 116,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => const Icon(
                                      Icons.account_circle,
                                      size: 116,
                                    ),
                                  )
                                : const Icon(
                                    Icons.account_circle,
                                    size: 116,
                                    color: Colors.grey,
                                  ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                              onPressed: _updateProfileImage,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      user?['full_name'] ?? 'Guest User',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (user?['email'] != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        user!['email'],
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (currentUserProfile?.bio?.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          currentUserProfile!.bio!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Account Actions
            _buildSectionHeader('Account'),
            _buildListTileWithIcon(
              icon: Icons.edit,
              title: 'Edit Profile',
              onTap: () => _navigateToEditProfile(),
            ),
            _buildListTileWithIcon(
              icon: Icons.security,
              title: 'Privacy & Security',
              onTap: () {},
            ),
            _buildListTileWithIcon(
              icon: Icons.notifications,
              title: 'Notifications',
              onTap: () {},
            ),
            
            const SizedBox(height: 16),
            
            // Support
            _buildSectionHeader('Support'),
            _buildListTileWithIcon(
              icon: Icons.help_outline,
              title: 'Help Center',
              onTap: () {},
            ),
            _buildListTileWithIcon(
              icon: Icons.email,
              title: 'Contact Us',
              onTap: () {},
            ),
            
            const SizedBox(height: 16),
            
            // Legal
            _buildSectionHeader('Legal'),
            _buildListTileWithIcon(
              icon: Icons.description,
              title: 'Terms of Service',
              onTap: () {},
            ),
            _buildListTileWithIcon(
              icon: Icons.privacy_tip,
              title: 'Privacy Policy',
              onTap: () {},
            ),
            
            const SizedBox(height: 24),
            
            // Logout Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: ElevatedButton.icon(
                onPressed: () => _showLogoutDialog(context),
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[50],
                  foregroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 24),
            
            // App Version
            Center(
              child: Text(
                'App Version 1.0.0',
                style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).primaryColor,
          fontWeight: FontWeight.w600,
          fontSize: 16,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
  
  Widget _buildListTileWithIcon({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: (iconColor ?? Theme.of(context).primaryColor).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor ?? Theme.of(context).primaryColor),
        ),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
  
  Future<void> _updateProfileImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 800,
      );
      
      if (pickedFile == null || !mounted) return;
      
      final authProvider = context.read<AuthProvider>();
      final imageFile = File(pickedFile.path);
      final fileSize = await imageFile.length();
      
      // Validate image size (max 5MB)
      const maxSize = 5 * 1024 * 1024;
      if (fileSize > maxSize) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Image size should be less than 5MB')),
          );
        }
        return;
      }
      
      // Show loading indicator
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: CircularProgressIndicator(),
          ),
        );
      }
      
      // Upload the image and update profile
      await authProvider.updateProfile({
        'profile_image': imageFile,
      });
      
      // Refresh user info
      await authProvider.getUserInfo();
      
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated successfully')),
        );
        setState(() {}); // Refresh UI
      }
    } catch (e) {
      debugPrint('Error updating profile image: $e');
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog if open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update profile image: ${e.toString()}')),
        );
      }
    }
  }
  
  void _navigateToEditProfile() {
    final authProvider = context.read<AuthProvider>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NewUserProfileScreen(
          profile: Profile(
            id: authProvider.userInfo?['id']?.toString() ?? '',
            username: authProvider.userInfo?['username']?.toString() ?? '',
            fullName: authProvider.userInfo?['full_name']?.toString() ?? '',
            email: authProvider.userInfo?['email']?.toString() ?? '',
            bio: authProvider.userInfo?['bio']?.toString() ?? '',
            phoneNumber: authProvider.userInfo?['phone']?.toString() ?? '',
            userType: 'user',
            averageRating: 0.0,
            totalReviews: 0,
            isOnline: false,
            rateType: 'hourly',
            profileViews: 0,
          ),
          isCurrentUser: true,
        ),
      ),
    );
  }
  
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                final authProvider = context.read<AuthProvider>();
                await authProvider.logout();
                if (mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                }
              },
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );
  }

  // Method to build the unauthenticated view
  Widget _buildUnauthenticatedView(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final isAuthenticated = authProvider.isAuthenticated;

    if (!isAuthenticated) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.account_circle_outlined,
                size: 80,
                color: Theme.of(context).primaryColor.withOpacity(0.8),
              ),
              const SizedBox(height: 24),
              Text(
                'Please sign in to view profiles',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'Sign in to discover and connect with other users',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: 200,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const LoginScreen(),
                      ),
                    );
                    if (result == true) {
                      _refresh();
                    }
                  },
                  icon: const Icon(Icons.login),
                  label: const Text('Sign In'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Show error message if there's an error and no profiles to display
    final error = context.watch<ProfileProvider>().error;
    if (error != null && _searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 64,
                color: Colors.red,
              ),
              const SizedBox(height: 16),
              Text(
                'Failed to load profiles',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.red,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _getUserFriendlyError(error),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                  const SizedBox(width: 16),
                  if (error.contains('network'))
                    ElevatedButton.icon(
                      onPressed: () {
                        // Open device settings or network settings
                      },
                      icon: const Icon(Icons.wifi_off),
                      label: const Text('Check Connection'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    // Show loading indicator if loading and no profiles yet
    if (_isSearchLoading && _searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              'Finding profiles near you...',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'This may take a moment',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    // Show empty state
    final currentProfiles = _isSearching ? _searchResults : context.watch<ProfileProvider>().profiles;
    if (currentProfiles.isEmpty) {
      return Center(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 40),
                  Icon(
                    _isSearching ? Icons.search_off_rounded : Icons.people_outline,
                    size: 80,
                    color: Theme.of(context).primaryColor.withOpacity(0.6),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'No profiles found',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: MediaQuery.of(context).size.width * 0.7,
                    child: const Text(
                      'Try adjusting your search or check back later for new profiles.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (_isSearching)
                    OutlinedButton.icon(
                      onPressed: () {
                        _searchController.clear();
                        _performSearch('');
                        FocusScope.of(context).unfocus();
                      },
                      icon: const Icon(Icons.clear, size: 18),
                      label: const Text('Clear Search'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    )
                  else
                    Column(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh, size: 20),
                          label: const Text('Refresh'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () {
                            // TODO: Navigate to settings or preferences
                          },
                          child: const Text('Adjust Preferences'),
                        ),
                      ],
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Show nearby indicator when on Nearby tab
    final isNearbyTab = _currentIndex == 1;
    
    return RefreshIndicator(
      onRefresh: _isSearching ? () async {} : _refresh,
      child: Column(
        children: [
          // Tab indicator or search header
          if (_isSearching) 
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
              child: Row(
                children: [
                  Text(
                    '${_searchResults.length} ${_searchResults.length == 1 ? 'result' : 'results'} found',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      _performSearch('');
                    },
                    child: const Text('Clear'),
                  ),
                ],
              ),
            )
          else if (isNearbyTab)
            Container(
              padding: const EdgeInsets.only(top: 8, bottom: 12, left: 16, right: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Row
                  Row(
                    children: [
                      // Back Button
                      GestureDetector(
                        onTap: () => setState(() => _currentIndex = 0),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: Theme.of(context).primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Title
                      Text(
                        'Nearby Professionals',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const Spacer(),
                      // Refresh Button
                      IconButton(
                        onPressed: _refresh,
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: Theme.of(context).primaryColor,
                          size: 22,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                          padding: const EdgeInsets.all(10),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Location Chip
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Theme.of(context).primaryColor.withOpacity(0.15),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 16,
                          color: Theme.of(context).primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Within 10km • ${currentProfiles.length} available',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).primaryColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          
          if (_isSearching || isNearbyTab)
            const Divider(height: 1),
          
          // Profiles list with optimized scrolling
          Expanded(
            child: ProfileList(
              controller: _scrollController,
              profiles: _isSearching ? _searchResults : context.watch<ProfileProvider>().profiles,
              isLoading: _isSearchLoading && !_isSearching,
              onRefresh: _isSearching ? null : _refresh,
              showDistance: isNearbyTab,
            ),
          ),
        ],
      ),
    );
  }

  String _getUserFriendlyError(String error) {
    if (error.toLowerCase().contains('network') || 
        error.toLowerCase().contains('internet') ||
        error.toLowerCase().contains('connection')) {
      return 'Unable to connect to the server. Please check your internet connection and try again.';
    } else if (error.toLowerCase().contains('timeout')) {
      return 'The request timed out. Please check your connection and try again.';
    } else if (error.toLowerCase().contains('unauthorized') || 
               error.toLowerCase().contains('unauthenticated')) {
      return 'Your session has expired. Please sign in again.';
    } else if (error.toLowerCase().contains('server')) {
      return 'We\'re experiencing server issues. Please try again later.';
    } else if (error.toLowerCase().contains('not found')) {
      return 'The requested resource was not found.';
    } else {
      return 'An unexpected error occurred: $error';
    }
  }
}
