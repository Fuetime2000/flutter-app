import 'package:flutter/material.dart';

class VerificationBadge extends StatelessWidget {
  final bool isVerified;
  final double size;
  final String? tooltip;

  const VerificationBadge({
    Key? key,
    required this.isVerified,
    this.size = 16.0,
    this.tooltip,
  }) : super(key: key);

  factory VerificationBadge.withTooltip({
    Key? key,
    required bool isVerified,
    double size = 16.0,
  }) {
    return VerificationBadge(
      key: key,
      isVerified: isVerified,
      size: size,
      tooltip: 'Verified Account',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isVerified) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(3.0),
      decoration: BoxDecoration(
        color: Colors.green,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.green.shade700,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 2.0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Icon(
        Icons.verified,
        size: size - 2.0,
        color: Colors.white,
      ),
    );
  }
}
