import 'package:flutter/material.dart';
import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/services/location_service.dart';
import 'package:fuetime_app/services/api_service.dart';

class DistanceWidget extends StatefulWidget {
  final String userId;
  final Profile profile;
  final TextStyle? style;
  final String? loadingText;
  final String? errorText;
  final String? permissionDeniedText;

  const DistanceWidget({
    Key? key,
    required this.userId,
    required this.profile,
    this.style,
    this.loadingText = 'Calculating distance...',
    this.errorText = 'Distance not available',
    this.permissionDeniedText = 'Enable location to see distance',
  }) : super(key: key);

  @override
  _DistanceWidgetState createState() => _DistanceWidgetState();
}

class _DistanceWidgetState extends State<DistanceWidget> {
  String? _distance;
  bool _isLoading = true;
  bool _hasError = false;
  bool _permissionDenied = false;
  final LocationService _locationService = LocationService();

  @override
  void initState() {
    super.initState();
    _checkLocationAndCalculateDistance();
  }

  Future<void> _checkLocationAndCalculateDistance() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
      _permissionDenied = false;
    });

    try {
      // Check if target user has location data
      if (widget.profile.latitude == null || widget.profile.longitude == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _hasError = true;
            _distance = 'Location unavailable';
          });
        }
        return;
      }

      // Get current position
      final position = await _locationService.getCurrentPosition();
      if (position == null) {
        setState(() {
          _permissionDenied = true;
          _isLoading = false;
        });
        return;
      }

      // Calculate distance
      final distanceInKm = _locationService.calculateDistance(
        position.latitude,
        position.longitude,
        widget.profile.latitude!,
        widget.profile.longitude!,
      );

      // Format distance for display
      final formattedDistance = _locationService.formatDistance(distanceInKm);

      if (mounted) {
        setState(() {
          _distance = '$formattedDistance away';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error calculating distance: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_permissionDenied) {
      return GestureDetector(
        onTap: _checkLocationAndCalculateDistance,
        child: Text(
          widget.permissionDeniedText!,
          style: (widget.style ?? Theme.of(context).textTheme.bodySmall)?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            decoration: TextDecoration.underline,
          ),
        ),
      );
    }

    return Text(
      _isLoading
          ? widget.loadingText ?? '...'
          : _hasError
              ? widget.errorText ?? 'N/A'
              : _distance ?? widget.errorText ?? 'N/A',
      style: widget.style ?? Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Colors.grey[600],
        fontSize: 12,
      ),
    );
  }
}
