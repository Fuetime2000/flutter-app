import 'package:flutter/material.dart';
import 'package:fuetime_app/constants/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fuetime_app/providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Start auth initialization immediately without waiting for post frame callback
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    if (!mounted) return;

    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      print('SplashScreen: Starting auth initialization');

      // Initialize authentication asynchronously
      await authProvider.initialize();

      if (!mounted) return;

      print('SplashScreen: Auth state - isAuthenticated: ${authProvider.isAuthenticated}, isLoading: ${authProvider.isLoading}');

      // Add a minimal delay for smooth UI transition (reduced from 500ms to 100ms)
      await Future.delayed(const Duration(milliseconds: 100));

      if (!mounted) return;

      // Navigate based on the authentication state
      if (authProvider.isAuthenticated) {
        print('SplashScreen: User is authenticated, navigating to home');
        if (mounted) {
          GoRouter.of(context).go('/home');
        }
      } else {
        print('SplashScreen: User is not authenticated, navigating to login');
        if (mounted) {
          GoRouter.of(context).go('/login');
        }
      }
    } catch (e) {
      print('SplashScreen: Error during auth initialization: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to initialize app. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipOval(
              child: Container(
                width: 200,
                height: 200,
                child: Image.asset(
                  'assets/images/Flogo.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => 
                      const Icon(Icons.error, size: 50, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (_isLoading)
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            if (_error != null) ...[
              const SizedBox(height: 20),
              Text(
                _error!,
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _error = null;
                  });
                  _checkAuthAndNavigate();
                },
                child: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
