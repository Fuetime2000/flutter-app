import 'package:flutter/material.dart';
import '../models/profile.dart';
import 'profile_card.dart';
import 'shimmer_loading.dart';

class ProfileList extends StatefulWidget {
  final ScrollController controller;
  final List<Profile> profiles;
  final bool isLoading;
  final Future<void> Function()? onRefresh;
  final bool showDistance;

  const ProfileList({
    Key? key,
    required this.controller,
    required this.profiles,
    required this.isLoading,
    this.onRefresh,
    this.showDistance = false,
  }) : super(key: key);

  @override
  _ProfileListState createState() => _ProfileListState();
}

class _ProfileListState extends State<ProfileList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    return NotificationListener<ScrollNotification>(
      onNotification: (scrollNotification) {
        // Prevent bouncing when overscrolling
        if (scrollNotification is OverscrollNotification) {
          return true;
        }
        return false;
      },
      child: widget.onRefresh != null
          ? RefreshIndicator(
              onRefresh: widget.onRefresh!,
              child: _buildListView(),
            )
          : _buildListView(),
    );
  }

  Widget _buildListView() {
    if (widget.isLoading && widget.profiles.isEmpty) {
      return _buildShimmerList();
    }

    return ListView.builder(
      controller: widget.controller,
      padding: const EdgeInsets.only(bottom: 90), // Space for bottom navigation
      itemCount: widget.profiles.length + (widget.isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= widget.profiles.length) {
          return _buildShimmerItem();
        }
        
        final profile = widget.profiles[index];
        return ProfileCard(
          key: ValueKey('profile_${profile.id}'),
          profile: profile,
          showDistance: widget.showDistance,
        );
      },
      // Performance optimizations
      addAutomaticKeepAlives: true,
      addRepaintBoundaries: true,
      addSemanticIndexes: true,
      cacheExtent: 500, // Cache more items offscreen
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 90, top: 8.0),
      itemCount: 10, // Number of shimmer items to show
      itemBuilder: (context, index) => _buildShimmerItem(),
    );
  }

  Widget _buildShimmerItem() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Shimmer avatar
          ShimmerLoading(
            isLoading: true,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
          const SizedBox(width: 16.0),
          // Shimmer text content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerText(width: 200, height: 16, margin: const EdgeInsets.only(bottom: 8.0)),
                ShimmerText(width: 150, height: 14, margin: const EdgeInsets.only(bottom: 4.0)),
                ShimmerText(width: 100, height: 14, margin: const EdgeInsets.only(bottom: 4.0)),
                if (widget.showDistance)
                  ShimmerText(width: 80, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
