import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

// Auth Screens
import 'package:fuetime_app/screens/auth/login_screen.dart';
import 'package:fuetime_app/screens/auth/register_screen.dart';
import 'package:fuetime_app/screens/auth/registration_type_screen.dart';
import 'package:fuetime_app/screens/auth/forgot_password_screen.dart';
import 'package:fuetime_app/screens/auth/auth_callback_screen.dart';

// Job Screens
import 'package:fuetime_app/screens/jobs/job_list_screen.dart';
import 'package:fuetime_app/screens/jobs/create_job_screen.dart';
import 'package:fuetime_app/screens/jobs/job_requests_screen.dart';

// Other Screens
import 'package:fuetime_app/screens/chat/chat_list_screen.dart';
import 'package:fuetime_app/screens/home_screen.dart';
import 'package:fuetime_app/screens/nearby_screen.dart';
import 'package:fuetime_app/screens/profile_management_screen.dart';
import 'package:fuetime_app/screens/splash_screen.dart';
import 'package:fuetime_app/screens/user_profile_screen.dart';
import 'package:fuetime_app/screens/wallet/wallet_screen.dart';

class AppRoutes {
  // Route names
  static const String splash = '/';
  static const String home = '/home';
  static const String login = '/login';
  static const String register = '/register';
  static const String registerType = '/register/type';
  static const String forgotPassword = '/forgot-password';
  static const String nearby = '/nearby';
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String chatList = '/chats';
  static const String wallet = '/wallet';
  static const String jobs = '/jobs';
  static const String jobRequests = '$jobs/requests';
  static const String authCallback = '/auth-callback';

  // GoRouter routes configuration
  static final List<RouteBase> routes = [
    GoRoute(
      path: splash,
      name: 'splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: login,
      name: 'login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: register,
      name: 'register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: registerType,
      name: 'registerType',
      builder: (context, state) => const RegistrationTypeScreen(),
    ),
    GoRoute(
      path: forgotPassword,
      name: 'forgotPassword',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: home,
      name: 'home',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: nearby,
      name: 'nearby',
      builder: (context, state) => const NearbyScreen(),
    ),
    GoRoute(
      path: profile,
      name: 'profile',
      builder: (context, state) {
        final userId = state.uri.queryParameters['userId'] ?? '';
        return UserProfileScreen(userId: userId);
      },
    ),
    GoRoute(
      path: editProfile,
      name: 'editProfile',
      builder: (context, state) => const ProfileManagementScreen(),
    ),
    GoRoute(
      path: chatList,
      name: 'chatList',
      builder: (context, state) => const ChatListScreen(),
    ),
    GoRoute(
      path: wallet,
      name: 'wallet',
      builder: (context, state) => const WalletScreen(),
    ),
    GoRoute(
      path: jobs,
      name: 'jobs',
      builder: (context, state) => const JobListScreen(),
      routes: [
        GoRoute(
          path: 'requests',
          name: 'jobRequests',
          builder: (context, state) => const JobRequestsScreen(),
        ),
      ],
    ),
    GoRoute(
      path: authCallback,
      name: 'authCallback',
      builder: (context, state) => const AuthCallbackScreen(),
    ),
  ];
}
