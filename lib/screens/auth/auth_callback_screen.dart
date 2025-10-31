import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fuetime_app/providers/auth_provider.dart';

class AuthCallbackScreen extends StatefulWidget {
  final String? token;

  const AuthCallbackScreen({super.key, this.token});

  @override
  State<AuthCallbackScreen> createState() => _AuthCallbackScreenState();
}

class _AuthCallbackScreenState extends State<AuthCallbackScreen> {
  @override
  void initState() {
    super.initState();
    _handleLogin();
  }

  Future<void> _handleLogin() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (widget.token != null && widget.token!.isNotEmpty) {
      final success = await authProvider.loginWithToken(widget.token!);
      if (success) {
        // Use context.go for navigation within GoRouter
        context.go('/home');
      } else {
        context.go('/login');
      }
    } else {
      // If no token, redirect to login
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text('Finalizing your login...'),
          ],
        ),
      ),
    );
  }
}
