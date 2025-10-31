import 'dart:async';
import 'dart:core';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/app_colors.dart';
import '../../models/chat_models.dart';
import '../../providers/chat_provider.dart';
import '../auth/login_screen.dart';

class ChatDetailScreen extends StatefulWidget {
  final int otherUserId;
  final String otherUserName;
  final String? otherUserPhoto;

  const ChatDetailScreen({
    Key? key,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserPhoto,
  }) : super(key: key);

  @override
  _ChatDetailScreenState createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  int? _currentUserId;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  bool _isSending = false;
  bool _isBlocked = false;
  Timer? _sendDebounceTimer;

  @override
  void initState() {
    super.initState();

    // Load current user ID immediately to fix message display issues
    _loadCurrentUserId();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chatProvider = context.read<ChatProvider>();
      chatProvider.setActiveChat(widget.otherUserId).then((_) {
        // Mark messages as read after loading them
        chatProvider.markMessagesAsRead(widget.otherUserId);
      });
    });

    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
          }
        });
      }
    });

    _messageController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<ChatProvider>(context, listen: false).clearActiveChat();
      }
    });
    _sendDebounceTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUserId() async {
    // Instead of loading from SharedPreferences, get from ChatProvider
    // This ensures consistency between provider and screen
    final chatProvider = context.read<ChatProvider>();

    // Listen for changes to currentUserId in the provider
    if (chatProvider.currentUserId != null) {
      setState(() {
        _currentUserId = chatProvider.currentUserId;
      });
      debugPrint('✅ Loaded current user ID from provider: $_currentUserId');
      return;
    }

    // If provider doesn't have it yet, set up a listener and wait
    debugPrint('⏳ Provider currentUserId is null, waiting...');

    // Fallback to SharedPreferences if provider doesn't have it yet
    try {
      final prefs = await SharedPreferences.getInstance();
      final dynamic userId = prefs.get('user_id');

      if (userId == null) {
        if (mounted) {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (context) => const LoginScreen()));
        }
        return;
      }

      final int? parsedUserId = userId is int ? userId : (userId is String ? int.tryParse(userId) : null);

      if (mounted) {
        setState(() {
          _currentUserId = parsedUserId;
        });
        debugPrint('✅ Loaded current user ID from SharedPreferences: $_currentUserId');
      }

      if (parsedUserId == null) {
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      debugPrint('Error loading current user ID: $e');
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }


  // Mask sensitive information in the message text
  String _maskSensitiveInfo(String text) {
    // Mask email addresses
    String maskedText = text.replaceAllMapped(
      RegExp(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b'),
      (match) {
        final email = match.group(0)!;
        final parts = email.split('@');
        if (parts.length == 2) {
          final username = parts[0];
          final domain = parts[1];
          final maskedUsername = username.length > 2 
              ? '${username[0]}***${username.substring(username.length - 1)}' 
              : '***';
          return '$maskedUsername@$domain';
        }
        return '***@***';
      },
    );

    // Mask phone numbers (supports various formats)
    maskedText = maskedText.replaceAllMapped(
      RegExp(r'(\+?\d{1,3}[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}'),
      (match) {
        final phone = match.group(0)!;
        final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.length >= 10) {
          final lastFour = digits.substring(digits.length - 4);
          return '***-***-$lastFour';
        }
        return '***-***-****';
      },
    );

    return maskedText;
  }

  Future<void> _sendMessage() async {
    final originalMessage = _messageController.text.trim();
    if (originalMessage.isEmpty || _isSending) return;

    // Mask sensitive information before sending
    final messageText = _maskSensitiveInfo(originalMessage);
    
    // If the message only contained sensitive info and is now empty after masking, don't send
    if (messageText.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message contains only sensitive information that was masked'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Show a warning if the message was modified
    if (messageText != originalMessage) {
      final shouldSend = await showDialog<bool>(
        context: context,
        builder: (context) => Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.9,
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).dialogBackgroundColor,
              borderRadius: BorderRadius.circular(16.0),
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
                // Header with icon
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.shield_outlined,
                    size: 36,
                    color: Colors.orange[700],
                  ),
                ),
                const SizedBox(height: 20),
                
                // Title
                Text(
                  'Sensitive Information Detected',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.visible,
                ),
                const SizedBox(height: 12),
                
                // Description
                Text(
                  'For your security, we\'ll mask personal information in your message:',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                
                // Info box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark 
                        ? Colors.orange.withOpacity(0.1) 
                        : Colors.orange[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.orange.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: Colors.orange[700],
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Email addresses and phone numbers will be partially hidden to protect your privacy.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.orange[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                
                // Buttons
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: MediaQuery.of(context).size.width * 0.3,
                      ),
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(
                              color: Theme.of(context).dividerColor,
                              width: 1,
                            ),
                          ),
                        ),
                        child: const Text('Edit Message'),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: MediaQuery.of(context).size.width * 0.3,
                      ),
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text('Send Securely', 
                          style: TextStyle(color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

      if (shouldSend != true) {
        // User chose to edit the message, restore original text and focus
        _messageController.text = originalMessage;
        _focusNode.requestFocus();
        return;
      }
    }

    // Cancel any existing debounce timer
    _sendDebounceTimer?.cancel();

    // Store the message text to clear later
    final textToClear = _messageController.text;

    // Clear the input field immediately for better UX
    _messageController.clear();

    // Set sending state
    setState(() {
      _isSending = true;
    });

    try {
      // Send message - the provider handles optimistic updates
      await context.read<ChatProvider>().sendMessage(widget.otherUserId, messageText);

      // Only update UI if we're still mounted and on the same chat
      if (mounted && context.read<ChatProvider>().activeChatPartnerId == widget.otherUserId) {
        // Single setState call for better performance
        setState(() {
          // Message is already added by the provider, just update UI state
        });

        // Scroll to bottom after a brief delay to ensure message is rendered
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scrollController.hasClients) {
            _scrollController.animateTo(
              0.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
            );
          }
        });
      }

      // Set a debounce timer to prevent rapid successive sends
      _sendDebounceTimer = Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {
            _isSending = false;
          });
        }
      });
    } catch (e) {
      debugPrint('❌ Error sending message: $e');
      if (mounted) {
        // Restore the message text if sending failed
        _messageController.text = textToClear;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to send message. Please try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } finally {
      // Only set sending to false if debounce timer didn't handle it
      if (_sendDebounceTimer == null && mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _showChatOptions() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('View Profile'),
                onTap: () {
                  Navigator.pop(context);
                  _viewUserProfile();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Clear Chat', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _confirmClearChat();
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClearChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Chat History'),
        content: const Text('Are you sure you want to delete all messages in this chat? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final chatProvider = context.read<ChatProvider>();
        await chatProvider.clearChatHistory(widget.otherUserId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Chat history cleared')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to clear chat history')),
          );
        }
      }
    }
  }

  Future<void> _onMessageLongPress(Message message) async {
    // Use effective ownership determination for messages with invalid sender IDs
    final isCurrentUser = _currentUserId != null && (
      message.senderId == _currentUserId ||
      (message.senderId == 0) // Default to not owned for messages with invalid sender ID
    );

    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCurrentUser) ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete Message', style: TextStyle(color: Colors.red)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy Text'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (result == 'delete') {
      _confirmDeleteMessage(message);
    } else if (result == 'copy') {
      await Clipboard.setData(ClipboardData(text: message.content));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message copied to clipboard')),
        );
      }
    }
  }

  Future<void> _confirmDeleteMessage(Message message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Message'),
        content: const Text('Are you sure you want to delete this message? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final chatProvider = context.read<ChatProvider>();
        await chatProvider.deleteMessage(message.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Message deleted')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to delete message')),
          );
        }
      }
    }
  }

  Future<void> _viewUserProfile() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('User Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryColor.withOpacity(0.3), width: 2),
              ),
              child: ClipOval(
                child: widget.otherUserPhoto != null && widget.otherUserPhoto!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: widget.otherUserPhoto!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: AppColors.primaryColor.withOpacity(0.1),
                          child: Icon(Icons.person, color: AppColors.primaryColor, size: 40),
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: AppColors.primaryColor.withOpacity(0.1),
                          child: Icon(Icons.person, color: AppColors.primaryColor, size: 40),
                        ),
                      )
                    : Container(
                        color: AppColors.primaryColor.withOpacity(0.1),
                        child: Icon(Icons.person, color: AppColors.primaryColor, size: 40),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.otherUserName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()}y ago';
    } else if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()}mo ago';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  Widget _buildMessageContent(String content, bool isMe, bool isDark) {
    // Apply masking to the content before displaying
    final displayContent = _maskSensitiveInfo(content);
    
    return Text(
      displayContent,
      style: TextStyle(
        color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black87),
        fontSize: 16,
      ),
    );
  }

  Widget _buildModernMessageBubble(Message message, bool isMe, bool isDark) {
    return GestureDetector(
      onLongPress: () => _onMessageLongPress(message),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Row(
          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe) ...[
              Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(right: 8, bottom: 2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primaryColor.withOpacity(0.3), width: 1.5),
                ),
                child: ClipOval(
                  child: widget.otherUserPhoto != null && widget.otherUserPhoto!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: widget.otherUserPhoto!,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: AppColors.primaryColor.withOpacity(0.1),
                            child: Icon(Icons.person, color: AppColors.primaryColor, size: 20),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: AppColors.primaryColor.withOpacity(0.1),
                            child: Icon(Icons.person, color: AppColors.primaryColor, size: 20),
                          ),
                          // Performance optimization: reduce memory usage
                          memCacheWidth: 72,
                          memCacheHeight: 72,
                          maxWidthDiskCache: 150,
                          maxHeightDiskCache: 150,
                        )
                      : Container(
                          color: AppColors.primaryColor.withOpacity(0.1),
                          child: Icon(Icons.person, color: AppColors.primaryColor, size: 20),
                        ),
                ),
              ),
            ],
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                      minWidth: 0,
                    ),
                    child: Container(
                      margin: isMe
                          ? const EdgeInsets.only(bottom: 4)
                          : const EdgeInsets.only(bottom: 4, left: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: isMe
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [AppColors.primaryColor, AppColors.primaryColor.withOpacity(0.8)],
                              )
                            : null,
                        color: isMe ? null : isDark ? const Color(0xFF30363D) : const Color(0xFFF1F3F5),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(20),
                          topRight: const Radius.circular(20),
                          bottomLeft: Radius.circular(isMe ? 20 : 4),
                          bottomRight: Radius.circular(isMe ? 4 : 20),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isMe
                                ? AppColors.primaryColor.withOpacity(0.2)
                                : Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildMessageContent(message.content, isMe, isDark),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat('h:mm a').format(message.createdAt),
                                style: TextStyle(
                                  color: isMe ? Colors.white70 : isDark ? Colors.white60 : const Color(0xFF718096),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (isMe) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  message.isRead ? Icons.done_all_rounded : Icons.done_rounded,
                                  size: 12,
                                  color: message.isRead
                                      ? Colors.blue[100]!
                                      : Colors.white.withOpacity(0.7),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernInputField(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF30363D) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.grey[700]! : const Color(0xFFE2E8F0), width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              focusNode: _focusNode,
              maxLines: 5,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: isDark ? Colors.white : const Color(0xFF2D3748), fontSize: 16, fontWeight: FontWeight.w400),
              decoration: InputDecoration(
                hintText: 'Type a message...',
                hintStyle: TextStyle(color: isDark ? Colors.white54 : const Color(0xFF718096), fontSize: 16, fontWeight: FontWeight.w400),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 6),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: _isSending ? null : _sendMessage,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: _messageController.text.trim().isNotEmpty
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.primaryColor, AppColors.primaryColor.withOpacity(0.8)],
                          )
                        : null,
                    color: _messageController.text.trim().isEmpty ? (isDark ? Colors.grey[700] : const Color(0xFFE2E8F0)) : null,
                    shape: BoxShape.circle,
                    boxShadow: _messageController.text.trim().isNotEmpty
                        ? [BoxShadow(color: AppColors.primaryColor.withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 4))]
                        : null,
                  ),
                  child: _isSending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                        )
                      : Icon(
                          Icons.send_rounded,
                          color: _messageController.text.trim().isNotEmpty
                              ? Colors.white
                              : (isDark ? Colors.white54 : const Color(0xFF718096)),
                          size: 22,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mediaQuery = MediaQuery.of(context);

    return Consumer<ChatProvider>(
      builder: (context, chatProvider, child) {
        final messages = chatProvider.activeConversationMessages;
        final isLoading = chatProvider.isLoadingMessages;
        final error = chatProvider.errorMessage;

        // If current user ID is not loaded yet, show loading
        if (_currentUserId == null) {
          return Scaffold(
            backgroundColor: isDark ? const Color(0xFF0D1117) : const Color(0xFFF8FAFC),
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(80),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryColor, AppColors.primaryColor.withOpacity(0.85)],
                  ),
                  boxShadow: [BoxShadow(color: AppColors.primaryColor.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
                ),
                child: AppBar(
                  elevation: 0,
                  backgroundColor: Colors.transparent,
                  systemOverlayStyle: SystemUiOverlayStyle.light,
                  leading: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  title: Row(
                    children: [
                      Hero(
                        tag: 'avatar_${widget.otherUserId}',
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withOpacity(0.4), width: 2),
                          ),
                          child: ClipOval(
                            child: widget.otherUserPhoto != null && widget.otherUserPhoto!.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: widget.otherUserPhoto!,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      color: Colors.white.withOpacity(0.2),
                                      child: const Icon(Icons.person, color: Colors.white, size: 22),
                                    ),
                                    errorWidget: (context, url, error) => Container(
                                      color: Colors.white.withOpacity(0.2),
                                      child: const Icon(Icons.person, color: Colors.white, size: 22),
                                    ),
                                  )
                                : Container(
                                    color: Colors.white.withOpacity(0.2),
                                    child: const Icon(Icons.person, color: Colors.white, size: 22),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.otherUserName,
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: Colors.greenAccent,
                                    shape: BoxShape.circle,
                                    boxShadow: [BoxShadow(color: Colors.greenAccent.withOpacity(0.6), blurRadius: 6, spreadRadius: 1)],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text('Online', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                      child: IconButton(
                        icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                        onPressed: _showChatOptions,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            body: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    isDark ? const Color(0xFF0D1117) : const Color(0xFFF8FAFC),
                    isDark ? const Color(0xFF161B22) : Colors.white,
                  ],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(color: AppColors.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                      child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryColor), strokeWidth: 3),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Loading...',
                      style: TextStyle(color: isDark ? Colors.white70 : const Color(0xFF718096), fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF0D1117) : const Color(0xFFF8FAFC),
          resizeToAvoidBottomInset: false,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(80),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primaryColor, AppColors.primaryColor.withOpacity(0.85)],
                ),
                boxShadow: [BoxShadow(color: AppColors.primaryColor.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: AppBar(
                elevation: 0,
                backgroundColor: Colors.transparent,
                systemOverlayStyle: SystemUiOverlayStyle.light,
                leading: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                title: Row(
                  children: [
                    Hero(
                      tag: 'avatar_${widget.otherUserId}',
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withOpacity(0.4), width: 2),
                        ),
                        child: ClipOval(
                          child: widget.otherUserPhoto != null && widget.otherUserPhoto!.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: widget.otherUserPhoto!,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: Colors.white.withOpacity(0.2),
                                    child: const Icon(Icons.person, color: Colors.white, size: 22),
                                  ),
                                  errorWidget: (context, url, error) => Container(
                                    color: Colors.white.withOpacity(0.2),
                                    child: const Icon(Icons.person, color: Colors.white, size: 22),
                                  ),
                                )
                              : Container(
                                  color: Colors.white.withOpacity(0.2),
                                  child: const Icon(Icons.person, color: Colors.white, size: 22),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.otherUserName,
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Colors.greenAccent,
                                  shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(color: Colors.greenAccent.withOpacity(0.6), blurRadius: 6, spreadRadius: 1)],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text('Online', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                    child: IconButton(
                      icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                      onPressed: _showChatOptions,
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  isDark ? const Color(0xFF0D1117) : const Color(0xFFF8FAFC),
                  isDark ? const Color(0xFF161B22) : Colors.white,
                ],
              ),
            ),
            child: SafeArea(
              bottom: true,
              child: GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  children: [
                    Expanded(
                      child: isLoading
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(color: AppColors.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                                    child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryColor), strokeWidth: 3),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Loading messages...',
                                    style: TextStyle(color: isDark ? Colors.white70 : const Color(0xFF718096), fontSize: 16, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            )
                          : error != null
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.error_outline, color: Colors.red, size: 60),
                                      const SizedBox(height: 16),
                                      Text(
                                        'Error: $error',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: isDark ? Colors.white70 : Colors.red[700]),
                                      ),
                                      const SizedBox(height: 16),
                                      ElevatedButton(
                                        onPressed: () => chatProvider.setActiveChat(widget.otherUserId),
                                        child: const Text('Retry'),
                                      )
                                    ],
                                  ),
                                )
                              : messages.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(28),
                                            decoration: BoxDecoration(color: AppColors.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                                            child: Icon(Icons.chat_bubble_outline_rounded, size: 56, color: AppColors.primaryColor),
                                          ),
                                          const SizedBox(height: 24),
                                          Text(
                                            'Start the conversation',
                                            style: TextStyle(
                                              color: isDark ? Colors.white : const Color(0xFF2D3748),
                                              fontSize: 22,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: -0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Send a message to ${widget.otherUserName}',
                                            style: TextStyle(color: isDark ? Colors.white60 : const Color(0xFF718096), fontSize: 16, fontWeight: FontWeight.w400),
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    )
                                  : Container(
                                      decoration: BoxDecoration(
                                        color: isDark ? Colors.transparent : Colors.white.withOpacity(0.7),
                                        borderRadius: const BorderRadius.only(topLeft: Radius.circular(25), topRight: Radius.circular(25)),
                                      ),
                                      child: ListView.builder(
                                        controller: _scrollController,
                                        reverse: true,  // Show newest messages at the bottom
                                        physics: const BouncingScrollPhysics(),
                                        padding: const EdgeInsets.only(bottom: 16, top: 20, left: 16, right: 16),
                                        itemCount: messages.length,
                                        itemBuilder: (context, index) {
                                          final message = messages[index];

                                          // Safely determine if message is from current user
                                          final isMe = _currentUserId != null && message.senderId == _currentUserId;

                                          // Handle edge case where message has invalid sender ID (0)
                                          final effectiveIsMe = message.senderId == 0
                                              ? false // Default to received message for safety
                                              : isMe;

                                          // Debug logging for troubleshooting
                                          if (index == 0) {
                                            debugPrint('First message - senderId: ${message.senderId}, currentUserId: $_currentUserId, otherUserId: ${widget.otherUserId}, isMe: $isMe, effectiveIsMe: $effectiveIsMe');
                                          }

                                          // Show time if it's the last message or if there's a significant time gap from the next message
                                          final showTime = index == 0 ||
                                              (index > 0 &&
                                                  message.createdAt.difference(messages[index - 1].createdAt).inMinutes > 30);

                                          return AnimatedContainer(
                                            key: ValueKey('message_${message.id}'),
                                            duration: const Duration(milliseconds: 300),
                                            curve: Curves.easeOutBack,
                                            child: Column(
                                              children: [
                                                if (showTime)
                                                  Container(
                                                    margin: const EdgeInsets.only(bottom: 8, top: 16),
                                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                    decoration: BoxDecoration(
                                                      color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200],
                                                      borderRadius: BorderRadius.circular(16),
                                                    ),
                                                    child: Text(
                                                      _formatDate(message.createdAt),
                                                      style: TextStyle(
                                                        color: isDark ? Colors.white60 : Colors.grey[600],
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                _buildModernMessageBubble(message, effectiveIsMe, isDark),
                                              ],
                                            ),
                                          );
                                        },
                                        // Performance optimizations
                                        addAutomaticKeepAlives: false,
                                        addRepaintBoundaries: false,
                                        addSemanticIndexes: false,
                                      ),
                                    ),
                    ),
                    Container(
                      padding: EdgeInsets.only(
                        left: 16,
                        right: 16,
                        top: 12,
                        bottom: mediaQuery.viewInsets.bottom > 0 ? mediaQuery.viewInsets.bottom + 12 : 20,
                      ),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF21262D) : Colors.white,
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -2))],
                      ),
                      child: _buildModernInputField(isDark),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
