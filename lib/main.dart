import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/providers/profile_provider.dart';
import 'package:fuetime_app/providers/review_provider.dart';
import 'package:fuetime_app/providers/wallet_provider.dart';
import 'package:fuetime_app/providers/call_provider.dart';
import 'package:fuetime_app/providers/chat_provider.dart';
import 'package:fuetime_app/providers/job_request_provider.dart';
import 'package:fuetime_app/providers/saved_user_provider.dart';
import 'package:fuetime_app/models/job_posting.dart';
import 'package:fuetime_app/routes.dart';
import 'package:fuetime_app/theme/app_theme.dart';
import 'package:fuetime_app/services/auth_service.dart';
import 'package:fuetime_app/services/secure_storage_service.dart';

void main() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize Firebase
    await Firebase.initializeApp();
    debugPrint('Firebase initialized successfully');

    // Initialize secure storage service with migration support
    await SecureStorageService.initialize();
    await SecureStorageService.migrateFromOldVersion();
    debugPrint('Secure storage service initialized and migrated successfully');

    // Initialize services and providers
    final authService = AuthService();
    final authProvider = AuthProvider();
    
    // Initialize auth state before running the app
    debugPrint('Initializing auth state...');
    await authProvider.initialize();
    debugPrint('Auth state initialized. Authenticated: ${authProvider.isAuthenticated}');

    runApp(
      MultiProvider(
        providers: [
          Provider<AuthService>(create: (_) => authService),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider(create: (_) => WalletProvider()),
          ChangeNotifierProvider(create: (_) => ReviewProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
          ChangeNotifierProvider(create: (_) => CallProvider()),
          ChangeNotifierProvider(create: (_) => JobRequestProvider()),
          ChangeNotifierProvider(create: (_) => SavedUserProvider()),
          ChangeNotifierProvider(create: (_) => JobPostingProvider()),
        ],
        child: const MyApp(),
      ),
    );
  } catch (e, stackTrace) {
    debugPrint('Error during app initialization: $e');
    debugPrint('Stack trace: $stackTrace');
    // Run the app anyway with error state
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Error initializing app: $e'),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Use the centralized route configuration from AppRoutes
  static final _router = GoRouter(
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: true, // Enable debug logging
    routes: AppRoutes.routes,
    redirect: (BuildContext context, GoRouterState state) async {
      final authProvider = context.read<AuthProvider>();
      final isAuthRoute = state.matchedLocation.startsWith('/auth/');
      final isAuthCallback = state.matchedLocation == AppRoutes.authCallback;
      final isSplash = state.matchedLocation == AppRoutes.splash;
      final isLogin = state.matchedLocation == AppRoutes.login;
      final isRegister = state.matchedLocation == AppRoutes.register;
      
      debugPrint('Route change detected:');
      debugPrint('- Current route: ${state.matchedLocation}');
      debugPrint('- Auth state: ${authProvider.isAuthenticated ? 'Authenticated' : 'Not authenticated'}');
      debugPrint('- Loading: ${authProvider.isLoading}');
      
      // If we're still loading auth state, stay on splash or current route
      if (authProvider.isLoading) {
        debugPrint('Auth is still loading, staying on current route');
        return isSplash ? null : AppRoutes.splash;
      }
      
      // Handle auth callback specially
      if (isAuthCallback) {
        debugPrint('Handling auth callback');
        return null;
      }
      
      // If not authenticated and trying to access protected routes, redirect to login
      if (!authProvider.isAuthenticated && 
          !isAuthRoute && 
          !isSplash && 
          !isLogin && 
          !isRegister) {
        debugPrint('Not authenticated, redirecting to login');
        return AppRoutes.login;
      }
      
      // If authenticated and trying to access auth routes, redirect to home
      if (authProvider.isAuthenticated && (isLogin || isRegister || isSplash)) {
        debugPrint('Already authenticated, redirecting to home');
        return AppRoutes.home;
      }
      
      debugPrint('No redirect needed');
      return null;
    },
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'FueTime',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}
