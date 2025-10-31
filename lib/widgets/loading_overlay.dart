import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final double opacity;
  final Color? color;
  final Color? progressColor;
  final double progressSize;

  const LoadingOverlay({
    Key? key,
    required this.isLoading,
    required this.child,
    this.opacity = 0.5,
    this.color = Colors.black,
    this.progressColor,
    this.progressSize = 50.0,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Stack(
      children: [
        // Main content
        child,
        // Loading overlay
        if (isLoading)
          Positioned.fill(
            child: Opacity(
              opacity: opacity,
              child: Container(
                color: color,
              ),
            ),
          ),
        // Loading indicator
        if (isLoading)
          Center(
            child: Container(
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(10.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10.0,
                    spreadRadius: 1.0,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SpinKitFadingCircle(
                    color: progressColor ?? theme.primaryColor,
                    size: progressSize,
                  ),
                  const SizedBox(height: 16.0),
                  Text(
                    'Loading...',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
