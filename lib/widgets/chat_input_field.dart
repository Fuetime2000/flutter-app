import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class ChatInputField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSendPressed;
  final bool isSending;
  final ValueChanged<String>? onTextChanged;
  final List<Widget>? additionalActions;

  const ChatInputField({
    Key? key,
    required this.controller,
    required this.focusNode,
    required this.onSendPressed,
    this.isSending = false,
    this.onTextChanged,
    this.additionalActions,
  }) : super(key: key);

  @override
  State<ChatInputField> createState() => _ChatInputFieldState();
}

class _ChatInputFieldState extends State<ChatInputField> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final FocusNode _focusNode = FocusNode();

  void _handleSendMessage() {
    final text = widget.controller.text.trim();
    if (text.isNotEmpty) {
      widget.onSendPressed();
      
      // Clear and reset
      if (mounted) {
        widget.controller.clear();
        _focusNode.unfocus();
        _updateButtonState();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    
    // Add listeners
    widget.controller.addListener(_onTextChanged);
    
    // Initial state
    _updateButtonState();
  }
  
  void _onTextChanged() {
    if (mounted) {
      setState(() {});
      _updateButtonState();
    }
  }
  
  void _updateButtonState() {
    final hasText = widget.controller.text.trim().isNotEmpty;
    if (hasText) {
      _animationController.forward();
    } else {
      _animationController.reverse();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  Widget _buildIconButton({
    required IconData icon,
    required VoidCallback onPressed,
    required Color color,
    double size = 24,
    bool isActive = false,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isActive ? color.withOpacity(0.1) : Colors.transparent,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: color, size: size),
        onPressed: onPressed,
        padding: const EdgeInsets.all(12),
        splashRadius: 24,
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasText = widget.controller.text.trim().isNotEmpty;
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOutQuad,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[800] : Colors.grey[100],
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  style: GoogleFonts.roboto(
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.black87,
                    letterSpacing: 0.2,
                    height: 1.2,
                  ),
                  textAlignVertical: TextAlignVertical.center,
                  maxLines: 5,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: GoogleFonts.roboto(
                      color: isDark ? Colors.grey[500] : Colors.grey[600],
                      fontSize: 16,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (text) {
                    widget.onTextChanged?.call(text);
                    _updateButtonState();
                  },
                  onSubmitted: (_) => _handleSendMessage(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildIconButton(
              icon: Icons.send_rounded,
              color: hasText ? theme.primaryColor : Colors.grey,
              onPressed: hasText && !widget.isSending ? () => _handleSendMessage() : () {},
              isActive: hasText,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
  // Attachment options and emoji picker functionality removed as per requirements
}
