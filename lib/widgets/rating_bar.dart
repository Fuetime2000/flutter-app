import 'package:flutter/material.dart';

class RatingBar extends StatelessWidget {
  final double rating;
  final double itemSize;
  final Color? color;
  final bool showText;
  final int itemCount;

  const RatingBar({
    Key? key,
    required this.rating,
    this.itemSize = 20.0,
    this.color,
    this.showText = false,
    this.itemCount = 5,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = color ?? theme.colorScheme.primary;
    final inactiveColor = theme.colorScheme.surfaceVariant;
    
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(itemCount, (index) {
        // Calculate how much of the star should be filled (0.0 to 1.0)
        double fillValue = 0.0;
        if (index < rating.floor()) {
          fillValue = 1.0; // Fully filled star
        } else if (index == rating.floor() && rating % 1 > 0) {
          fillValue = rating % 1; // Partially filled star
        }

        return Stack(
          children: [
            // Background star (unfilled)
            Icon(
              Icons.star_border,
              size: itemSize,
              color: inactiveColor,
            ),
            // Filled portion
            ClipRect(
              clipper: _StarClipper(fillValue * itemSize),
              child: Icon(
                Icons.star,
                size: itemSize,
                color: activeColor,
              ),
            ),
          ],
        );
      })
      ..addAll([
        if (showText) ...[
          const SizedBox(width: 4),
          Text(
            rating.toStringAsFixed(1),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ]),
    );
  }
}

class _StarClipper extends CustomClipper<Rect> {
  final double width;

  _StarClipper(this.width);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(0, 0, width, size.height);
  }

  @override
  bool shouldReclip(_StarClipper oldClipper) {
    return oldClipper.width != width;
  }
}
