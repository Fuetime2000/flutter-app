import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:location/location.dart' as loc;

class LocationUtils {
  static Future<Position> getCurrentPosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled, request to enable them
      serviceEnabled = await Geolocator.openLocationSettings();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.');
      }
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied, we cannot request permissions.');
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  static Future<Map<String, dynamic>?> getAddressFromLatLng(double lat, double lng) async {
    final url = 'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1';
    
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'FueTimeApp/1.0 (your@email.com)',
        },
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return null;
    } catch (e) {
      debugPrint('Error getting address: $e');
      return null;
    }
  }

  static Future<List<dynamic>> searchLocation(String query) async {
    final url = 'https://nominatim.openstreetmap.org/search?q=$query&format=json&addressdetails=1&limit=5';
    
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'FueTimeApp/1.0 (your@email.com)',
        },
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return [];
    } catch (e) {
      debugPrint('Error searching location: $e');
      return [];
    }
  }

  static String formatAddress(Map<String, dynamic> place) {
    final address = place['address'] ?? {};
    final components = <String>[];
    
    if (address['road'] != null) {
      components.add(address['road']);
    }
    if (address['suburb'] != null) {
      components.add(address['suburb']);
    }
    if (address['city'] != null) {
      components.add(address['city']);
    } else if (address['town'] != null) {
      components.add(address['town']);
    } else if (address['village'] != null) {
      components.add(address['village']);
    }
    if (address['state'] != null) {
      components.add(address['state']);
    }
    if (address['postcode'] != null) {
      components.add(address['postcode']);
    }
    if (address['country'] != null) {
      components.add(address['country']);
    }
    
    return components.join(', ');
  }
}
