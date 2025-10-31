import 'package:flutter/material.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'package:fuetime_app/widgets/rating_bar.dart';
import 'package:cached_network_image/cached_network_image.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;
  final String? initialName;
  final String? initialPhotoUrl;

  const UserProfileScreen({
    super.key,
    required this.userId,
    this.initialName,
    this.initialPhotoUrl,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late Future<Map<String, dynamic>> _profileFuture;
  final ApiService _apiService = ApiService();
  final ScrollController _scrollController = ScrollController();

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final monthNames = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${monthNames[date.month - 1]} ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    try {
      setState(() {
        _profileFuture = Future.wait([
          _apiService.getUserProfile(widget.userId),
          _apiService.getPortfolio(widget.userId),
          _apiService.getUserReviews(widget.userId),
        ]).then((results) {
          return {
            'profile': results[0],
            'portfolio': results[1],
            'reviews': results[2],
          };
        });
      });
    } catch (e) {
      rethrow;
    }
  }

  Widget _buildProfileHeader(Profile profile, BuildContext context) {
    // Debug log the profile data
    debugPrint('Profile data:');
    debugPrint('Full Name: ${profile.fullName}');
    debugPrint('Photo URL: ${profile.photoUrl}');
    debugPrint('Profession: ${profile.profession}');
    debugPrint('Location: ${profile.location}');
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.yellow.shade100,  // Pale yellow
            Colors.purple.shade50,   // Pale purple
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile Image Container
            Container(
              margin: const EdgeInsets.only(right: 20),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Builder(
                    builder: (context) {
                      final photoUrl = profile.photoUrl;
                      final isValidUrl = photoUrl != null && photoUrl.isNotEmpty;
                      
                      return Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.surface,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(10),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: isValidUrl
                              ? CachedNetworkImage(
                                  imageUrl: ApiService.getProfileImageUrl(photoUrl),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: double.infinity,
                                  placeholder: (context, url) => Container(
                                    color: Colors.grey[200],
                                    child: const Center(
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) => Container(
                                    color: Colors.grey[200],
                                    child: const Icon(Icons.person, size: 40, color: Colors.grey),
                                  ),
                                )
                              : Container(
                                  color: Colors.grey[200],
                                  child: const Icon(Icons.person, size: 48, color: Colors.grey),
                                ),
                        ),
                      );
                    },
                  ),
                  // Online status indicator
                  if (profile.isOnline)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.surface,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Profile Info Column
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    profile.fullName,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (profile.profession != null && profile.profession!.isNotEmpty)
                    Text(
                      profile.profession!,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (profile.location != null && profile.location!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2.0),
                            child: Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              profile.location!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (profile.averageRating > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        RatingBar(
                          rating: profile.averageRating,
                          itemSize: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${profile.averageRating.toStringAsFixed(1)} (${profile.totalReviews})',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required BuildContext context,
    required String title,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> review, BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundImage: review['reviewer_photo'] != null && review['reviewer_photo'].isNotEmpty
                      ? CachedNetworkImageProvider(
                          ApiService.getProfileImageUrl(review['reviewer_photo']),
                        )
                      : const AssetImage('assets/default_avatar.png') as ImageProvider,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              review['is_anonymous'] == true
                                  ? 'Anonymous'
                                  : review['reviewer_name']?.toString() ?? 'User',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (review['created_at'] != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8.0),
                              child: Text(
                                _formatDate(review['created_at'].toString()),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: RatingBar(
                          rating: (review['rating'] as num?)?.toDouble() ?? 0.0,
                          itemSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (review['comment'] != null && review['comment'].toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                review['comment'].toString(),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(widget.initialName ?? 'Profile'),
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfileData,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _profileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Failed to load profile'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadProfileData,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Center(child: Text('No profile data available'));
            }

            final profileData = snapshot.data!['profile'];
            final portfolioData = snapshot.data!['portfolio'];
            final reviewsData = snapshot.data!['reviews'] is List ? snapshot.data!['reviews'] : [];
            
            final profile = Profile.fromJson(profileData);

            return SingleChildScrollView(
              controller: _scrollController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileHeader(profile, context),
                  
                  if (profile.bio != null && profile.bio!.isNotEmpty)
                    _buildSection(
                      context: context,
                      title: 'About',
                      child: Text(
                        profile.bio!,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),

                  if (profile.skills != null && profile.skills!.isNotEmpty)
                    _buildSection(
                      context: context,
                      title: 'Skills',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: profile.skills!
                            .split(',')
                            .where((s) => s.trim().isNotEmpty)
                            .map((skill) => Chip(
                                  label: Text(skill.trim()),
                                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                                ))
                            .toList(),
                      ),
                    ),

                  if (profile.experience != null && profile.experience!.isNotEmpty)
                    _buildSection(
                      context: context,
                      title: 'Experience',
                      child: Text(
                        '${profile.experience} years',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),

                  if (portfolioData != null && portfolioData['description'] != null)
                    _buildSection(
                      context: context,
                      title: 'Portfolio',
                      child: Text(
                        portfolioData['description'].toString(),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),

                  if (reviewsData.isNotEmpty)
                    _buildSection(
                      context: context,
                      title: 'Reviews (${reviewsData.length})',
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                profile.averageRating.toStringAsFixed(1),
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RatingBar(
                                    rating: profile.averageRating,
                                    itemSize: 20,
                                  ),
                                  Text(
                                    '${reviewsData.length} reviews',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ...reviewsData.take(3).map<Widget>((review) => _buildReviewCard(review, context)).toList(),
                          if (reviewsData.length > 3)
                            TextButton(
                              onPressed: () {
                                // TODO: Navigate to full reviews screen
                              },
                              child: const Text('View all reviews'),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
