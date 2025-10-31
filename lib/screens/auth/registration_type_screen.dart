import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

class RegistrationTypeScreen extends StatefulWidget {
  const RegistrationTypeScreen({super.key});

  @override
  State<RegistrationTypeScreen> createState() => _RegistrationTypeScreenState();
}

class _RegistrationTypeScreenState extends State<RegistrationTypeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Select Account Type',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),
            // User Registration Card
            _buildTypeCard(
              context,
              title: 'User Account',
              description: 'Create an account and show your skills to the world',
              icon: Icons.person_outline,
              onTap: () => _navigateToRegister(context, isClient: false),
            ),
            const SizedBox(height: 24),
            // Client Registration Card
            _buildTypeCard(
              context,
              title: 'Buisness Account',
              description: 'Create an account and find professionals',
              icon: Icons.business_center_outlined,
              onTap: () => _navigateToRegister(context, isClient: true),
            ),
            const SizedBox(height: 32),
            // Already have an account? Sign in
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Already have an account? Sign In'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 28,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _navigateToRegister(BuildContext context, {required bool isClient}) async {
    try {
      // Base URL for registration
      final baseUrl = isClient 
          ? 'https://fuetime.com/register/client'
          : 'https://fuetime.com/register';
      
      // Create separate deep links for user and client registration
      final redirectUrl = isClient
          ? 'fuetimeapp://auth/client/callback'
          : 'fuetimeapp://auth/user/callback';
      
      // Build the registration URL with parameters
      final uri = Uri.parse(baseUrl).replace(
        queryParameters: {
          'redirect_uri': Uri.encodeComponent(redirectUrl),
          'platform': 'mobile',
          'app_version': '1.0.0',
        },
      );
      
      final url = uri.toString();
      
      if (await canLaunchUrlString(url)) {
        await launchUrlString(
          url,
          mode: LaunchMode.externalApplication,
        );
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
