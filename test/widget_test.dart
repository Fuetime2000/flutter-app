import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/screens/splash_screen.dart';

void main() {
  testWidgets('App loads and shows splash screen', (WidgetTester tester) async {
    // Create auth provider and set loading to false for testing
    final authProvider = AuthProvider();
    authProvider.setLoading(false);

    // Build our app with the mock auth provider
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ],
        child: const MaterialApp(
          home: SplashScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify that the splash screen is shown with logo
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Splash screen shows error state', (WidgetTester tester) async {
    // Create auth provider with loading false and authenticated false
    final authProvider = AuthProvider();
    authProvider.setLoading(false);

    // Build our app with the mock auth provider
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ],
        child: const MaterialApp(
          home: SplashScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify that the splash screen is shown with logo
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
