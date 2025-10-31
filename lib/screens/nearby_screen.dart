import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_list.dart';

class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key});

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  bool _isLoading = true;
  String _statusMessage = 'Getting your location...';
  List<Profile> _nearbyUsers = [];
  Position? _currentPosition;
  final ScrollController _scrollController = ScrollController();
  double _radiusKm = 10.0; // Default 10km radius

  @override
  void initState() {
    super.initState();
    _checkPermissionAndFetchUsers();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissionAndFetchUsers() async {
    try {
      var status = await Permission.location.status;

      if (status.isDenied) {
        status = await Permission.location.request();
      }

      if (status.isGranted) {
        await _determinePosition();
        if (_currentPosition != null) {
          await _fetchAndFilterUsers();
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _statusMessage = 'Location permission is required to find nearby users.';
          });
        }
        if (status.isPermanentlyDenied) {
          openAppSettings();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Error checking permissions: $e';
        });
      }
    }
  }

  Future<void> _determinePosition() async {
    try {
      setState(() {
        _statusMessage = 'Getting your current location...';
      });
      
      _currentPosition = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Could not get your location: $e';
        });
      }
    }
  }

  Future<void> _fetchAndFilterUsers() async {
    if (_currentPosition == null) return;

    try {
      setState(() {
        _statusMessage = 'Loading nearby users...';
      });

      final profileProvider = context.read<ProfileProvider>();
      
      // Use a more robust approach - try different methods to get profiles
      List<Profile> allProfiles = [];
      
      try {
        // Try to use existing cached profiles first
        if (profileProvider.profiles.isNotEmpty) {
          print('Using cached profiles: ${profileProvider.profiles.length}');
          allProfiles = List.from(profileProvider.profiles);
        } else {
          // If no cached profiles, try to load without auth
          print('No cached profiles, attempting to load public profiles');
          await profileProvider.loadProfiles(
            refresh: true, 
            requireAuth: false,
            userType: 'user',
          );
          allProfiles = profileProvider.profiles;
        }
      } catch (e) {
        print('Error loading profiles: $e');
        
        // Check if we have any cached profiles to fall back on
        if (profileProvider.profiles.isNotEmpty) {
          print('Using fallback cached profiles');
          allProfiles = List.from(profileProvider.profiles);
        } else {
          // If no profiles available at all, show appropriate message
          if (mounted) {
            setState(() {
              _isLoading = false;
              _statusMessage = 'Unable to load user profiles.\nPlease ensure you are logged in and try again.';
            });
          }
          return;
        }
      }

      final List<Profile> nearbyProfiles = [];

      for (var profile in allProfiles) {
        // Skip profiles without location data
        if (profile.latitude == null || profile.longitude == null) continue;
        
        // Skip client and admin users
        if (profile.userType == 'client' || profile.userType == 'admin') continue;

        final distanceInMeters = Geolocator.distanceBetween(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
          profile.latitude!,
          profile.longitude!,
        );

        // Filter users within specified radius
        if (distanceInMeters <= (_radiusKm * 1000)) {
          nearbyProfiles.add(profile);
        }
      }

      if (mounted) {
        setState(() {
          _nearbyUsers = nearbyProfiles;
          _isLoading = false;
          if (_nearbyUsers.isEmpty) {
            _statusMessage = 'No users found within ${_radiusKm.toStringAsFixed(1)} km radius.\nTry increasing the search radius or refreshing.';
          } else {
            _statusMessage = '';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Unable to load nearby users.\nPlease check your internet connection and try again.';
        });
      }
      print('Error in _fetchAndFilterUsers: $e');
    }
  }

  void _showRadiusSettings() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        double tempRadius = _radiusKm;
        return AlertDialog(
          title: const Text('Search Radius'),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Current radius: ${tempRadius.toStringAsFixed(1)} km'),
                  Slider(
                    value: tempRadius,
                    min: 1.0,
                    max: 50.0,
                    divisions: 49,
                    label: '${tempRadius.toStringAsFixed(1)} km',
                    onChanged: (value) {
                      setDialogState(() {
                        tempRadius = value;
                      });
                    },
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _radiusKm = tempRadius;
                });
                Navigator.of(context).pop();
                _refreshNearbyUsers();
              },
              child: const Text('Apply'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _refreshNearbyUsers() async {
    try {
      setState(() {
        _isLoading = true;
        _statusMessage = 'Refreshing nearby users...';
        _nearbyUsers.clear(); // Clear existing users
      });
      
      // Always get fresh location and profiles
      await _determinePosition();
      if (_currentPosition != null) {
        await _fetchAndFilterUsers();
      } else {
        throw Exception('Could not get current location');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Error refreshing: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Users'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshNearbyUsers,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            onPressed: _showRadiusSettings,
            tooltip: 'Search radius settings',
          ),
        ],
      ),
      body: _buildBody(theme, size),
    );
  }

  Widget _buildBody(ThemeData theme, Size size) {
    if (_isLoading) {
      return _buildLoadingState(theme);
    }

    if (_statusMessage.toLowerCase().contains('error') || 
        _statusMessage.toLowerCase().contains('unable')) {
      return _buildErrorState(theme, size);
    }

    if (_nearbyUsers.isEmpty) {
      return _buildEmptyState(theme, size);
    }

    return _buildUserList(theme);
  }

  Widget _buildLoadingState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator.adaptive(
              valueColor: AlwaysStoppedAnimation<Color>(
                theme.primaryColor,
              ),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _statusMessage,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.textTheme.titleMedium?.color?.withOpacity(0.8),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(ThemeData theme, Size size) {
    return RefreshIndicator(
      onRefresh: _refreshNearbyUsers,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Container(
          height: size.height - 100,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 64,
                color: theme.colorScheme.error.withOpacity(0.8),
              ),
              const SizedBox(height: 24),
              Text(
                'Oops! Something went wrong',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  _statusMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _refreshNearbyUsers,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, Size size) {
    return RefreshIndicator(
      onRefresh: _refreshNearbyUsers,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Container(
          height: size.height - 100,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.people_outline_rounded,
                size: 72,
                color: theme.disabledColor.withOpacity(0.5),
              ),
              const SizedBox(height: 24),
              Text(
                'No Users Found',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  _statusMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 32),
              Column(
                children: [
                  ElevatedButton.icon(
                    onPressed: _refreshNearbyUsers,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    label: const Text('Refresh'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _showRadiusSettings,
                    icon: const Icon(Icons.tune_rounded, size: 20),
                    label: const Text('Adjust Search Radius'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.dividerColor.withOpacity(0.5),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Search Radius',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_radiusKm.toStringAsFixed(1)} km',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: theme.primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: theme.primaryColor,
                        inactiveTrackColor: theme.primaryColor.withOpacity(0.2),
                        thumbColor: theme.primaryColor,
                        overlayColor: theme.primaryColor.withOpacity(0.2),
                        valueIndicatorColor: theme.primaryColor,
                      ),
                      child: Slider(
                        value: _radiusKm,
                        min: 1,
                        max: 50,
                        divisions: 49,
                        label: '${_radiusKm.toStringAsFixed(1)} km',
                        onChanged: (value) {
                          setState(() {
                            _radiusKm = value;
                          });
                        },
                        onChangeEnd: (value) {
                          _refreshNearbyUsers();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserList(ThemeData theme) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: theme.cardColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_nearbyUsers.length} ${_nearbyUsers.length == 1 ? 'User' : 'Users'} Found',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: theme.primaryColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${_radiusKm.toStringAsFixed(1)} km',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshNearbyUsers,
            child: ProfileList(
              controller: _scrollController,
              profiles: _nearbyUsers,
              isLoading: false,
              showDistance: true,
              onRefresh: _refreshNearbyUsers,
            ),
          ),
        ),
      ],
    );
  }
}
