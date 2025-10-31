import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/chat_models.dart';
import 'chat_detail_screen.dart';
import 'package:fuetime_app/providers/chat_provider.dart';
import 'package:fuetime_app/constants/app_colors.dart';
import 'package:fuetime_app/screens/chat/new_conversation_screen.dart';

/// Screen that displays a list of chat conversations
class ChatListScreen extends StatefulWidget {
  static const routeName = '/chat-list';

  const ChatListScreen({Key? key}) : super(key: key);

  @override
  _ChatListScreenState createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    // Only load conversations if they haven't been loaded yet
    // This prevents unnecessary API calls and improves performance
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chatProvider = context.read<ChatProvider>();
      if (chatProvider.conversations.isEmpty && !chatProvider.isLoading) {
        chatProvider.loadConversations();
      }
    });
    _scrollController.addListener(_onScroll);
    _searchController.addListener(() {
      setState(() {}); // Re-render to apply filter
    });
  }
  
  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }



  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final chatProvider = context.read<ChatProvider>();
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    final scrollThreshold = maxScroll * 0.9;

    if (currentScroll >= scrollThreshold && !chatProvider.isLoading && chatProvider.hasMore) {
      chatProvider.loadConversations();
    }
  }


  Future<void> _navigateToChatDetail(Conversation conversation) async {
    // Validate conversation data before navigating
    if (conversation.userId <= 0) {
      debugPrint('❌ Invalid conversation user ID: ${conversation.userId}');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid conversation data')),
      );
      return;
    }

    final chatProvider = context.read<ChatProvider>();

    // Mark messages as read before navigating
    await chatProvider.markMessagesAsRead(conversation.userId);

    // Navigate to chat detail
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatDetailScreen(
          otherUserId: conversation.userId,
          otherUserName: conversation.fullName,
          otherUserPhoto: conversation.photo,
        ),
      ),
    );

    // When returning from the chat detail screen, refresh conversations
    if (mounted) {
      await chatProvider.loadConversations(refresh: true);
    }
  }

  Widget _buildErrorView(ChatProvider provider) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(
            provider.errorMessage ?? 'An error occurred',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: Colors.red),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => provider.loadConversations(refresh: true),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyView(ChatProvider provider) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.forum_outlined,
            size: 100,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 24),
          Text(
            provider.isLoading ? 'Loading your conversations...' : 'No conversations yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            provider.isLoading
                ? 'We\'re getting your messages ready'
                : 'Start a conversation by messaging a connection',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
          if (!provider.isLoading) ...[
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => provider.loadConversations(refresh: true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Refresh',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConversationList(ChatProvider provider) {
    final query = _searchController.text.toLowerCase();
    final conversations = provider.conversations.where((convo) {
      return convo.fullName.toLowerCase().contains(query);
    }).toList();

    if (conversations.isEmpty && _isSearching) {
      return const Center(
        child: Text('No results found.'),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.loadConversations(refresh: true),
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: conversations.length + (provider.hasMore && !_isSearching ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= conversations.length) {
            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final conversation = conversations[index];
          return _ConversationTile(
            conversation: conversation,
            onTap: () => _navigateToChatDetail(conversation),
          );
        },
      ),
    );
  }

  Widget _buildBody(ChatProvider provider) {
    // Show conversations immediately if available, even while loading new data
    if (provider.conversations.isNotEmpty) {
      return Stack(
        children: [
          _buildConversationList(provider),
          if (provider.isLoading && !_isSearching)
            const Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      );
    }

    // Only show loading/error states when no data is available
    if (provider.isLoading) {
      return _buildEmptyView(provider);
    }

    if (provider.errorMessage != null) {
      return _buildErrorView(provider);
    }

    return _buildEmptyView(provider);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(
      builder: (context, chatProvider, child) {
        return Scaffold(
          backgroundColor: Colors.grey[50],
          appBar: AppBar(
            title: _isSearching
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search...',
                      border: InputBorder.none,
                    ),
                    style: const TextStyle(fontSize: 18),
                  )
                : const Text(
                    'Messages',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
            elevation: 0,
            backgroundColor: Colors.white,
            foregroundColor: Colors.black87,
            actions: [
              IconButton(
                icon: Icon(_isSearching ? Icons.close : Icons.search, size: 26),
                onPressed: () {
                  setState(() {
                    _isSearching = !_isSearching;
                    if (!_isSearching) {
                      _searchController.clear();
                    }
                  });
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              child: _buildBody(chatProvider),
            ),
          ),
          // Floating action button removed as per request
        );
      },
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final VoidCallback onTap;
  static const String _baseUrl = 'http://10.126.101.213:5000';

  const _ConversationTile({
    Key? key,
    required this.conversation,
    required this.onTap,
  }) : super(key: key);

  String _getProfileImageUrl(String photoPath) {
    if (photoPath.isEmpty) return '';
    if (photoPath.startsWith('http')) return photoPath;
    
    // Ensure the path starts with a single forward slash
    String path = photoPath.startsWith('/') ? photoPath : '/$photoPath';
    // Remove any duplicate slashes that might occur
    path = path.replaceAll(RegExp(r'/+'), '/');
    return '$_baseUrl$path';
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(
      dateTime.year,
      dateTime.month,
      dateTime.day,
    );

    if (messageDate == today) {
      return DateFormat('h:mm a').format(dateTime);
    } else if (messageDate == yesterday) {
      return 'Yesterday';
    } else if (now.difference(dateTime).inDays < 7) {
      return DateFormat('EEEE').format(dateTime);
    } else {
      return DateFormat('MMM d').format(dateTime);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = conversation.unreadCount > 0;
    final lastMessageTime = conversation.lastMessage.createdAt;
    
    // Debug log the photo URL
    if (conversation.photo != null && conversation.photo!.isNotEmpty) {
      debugPrint('Loading conversation photo for ${conversation.fullName}:');
      debugPrint('Photo URL: ${conversation.photo}');
    }
    
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: hasUnread 
              ? Colors.blue.withOpacity(0.03) 
              : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: Colors.grey.shade100,
              width: 1,
            ),
          ),
        ),
        child: Row(
          children: [
            // Avatar with online status
            Stack(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hasUnread 
                          ? AppColors.primaryColor.withOpacity(0.8)
                          : Colors.grey.shade300,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: conversation.photo != null && conversation.photo!.isNotEmpty
                        ? Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.grey.shade300,
                                width: 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: CachedNetworkImage(
                                imageUrl: _getProfileImageUrl(conversation.photo!),
                                fit: BoxFit.cover,
                                width: 56,
                                height: 56,
                                cacheKey: conversation.photo,
                                maxHeightDiskCache: 1000,
                                memCacheHeight: 200,
                                httpHeaders: const {
                                  'Accept': 'image/*',
                                },
                                progressIndicatorBuilder: (context, url, progress) => Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      value: progress.progress,
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Theme.of(context).primaryColor,
                                      ),
                                    ),
                                  ),
                                ),
                                errorWidget: (context, url, error) {
                                  debugPrint('Failed to load image: $url');
                                  debugPrint('Error: $error');
                                  // Return a colored circle with initials
                                  return Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: Colors.blueGrey[100],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        conversation.fullName.isNotEmpty 
                                            ? conversation.fullName.split(' ').map((n) => n[0]).take(2).join().toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blueGrey,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          )
                        : Container(
                            color: Colors.grey[200],
                            child: Center(
                              child: Text(
                                conversation.fullName.isNotEmpty 
                                    ? conversation.fullName[0].toUpperCase() 
                                    : '?',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                // Online status indicator
                if (conversation.isOnline ?? false)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            
            const SizedBox(width: 16),
            
            // Message content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          conversation.fullName,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                            color: hasUnread ? Colors.black87 : Colors.grey[800],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        _formatTime(lastMessageTime),
                        style: TextStyle(
                          fontSize: 12,
                          color: hasUnread ? AppColors.primaryColor : Colors.grey[500],
                          fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.lastMessage.content,
                          style: TextStyle(
                            fontSize: 14,
                            color: hasUnread ? Colors.black87 : Colors.grey[600],
                            fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryColor,
                            shape: BoxShape.circle,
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
    );
  }
}
