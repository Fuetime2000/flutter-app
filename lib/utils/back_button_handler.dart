import 'package:flutter/material.dart';

class BackButtonHandler {
  static DateTime? _lastBackPressTime;

  static Future<bool> onWillPop(BuildContext context) async {
    final currentTime = DateTime.now();

    if (_lastBackPressTime == null || 
        currentTime.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = currentTime;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: Duration(seconds: 2),
        ),
      );
      return false;
    }
    return true;
  }
}
