import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:fuetime_app/models/transaction.dart';
import 'package:fuetime_app/screens/wallet/wallet_screen.dart';

void main() {
  group('WalletScreen', () {
    testWidgets('displays transaction with correctly formatted local time', (WidgetTester tester) async {
      // Arrange
      final transaction = Transaction(
        id: '1',
        amount: 100.0,
        description: 'Test Transaction',
        date: DateTime.parse('2023-01-01T12:00:00Z'), // UTC time
        status: 'completed',
      );

      // Act
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WalletScreen(),
          ),
        ),
      );

      // Assert
      final expectedDate = DateFormat('MMM dd, yyyy • hh:mm a').format(transaction.date.toLocal());
      expect(find.text(expectedDate), findsOneWidget);
    });
  });
}
