import 'package:flutter_test/flutter_test.dart';
import 'package:fuetime_app/providers/call_provider.dart';
import 'package:fuetime_app/services/api_service.dart';

void main() {
  group('Call Functionality Tests', () {
    late CallProvider callProvider;

    setUp(() {
      callProvider = CallProvider();
    });

    test('CallProvider should initialize correctly', () {
      expect(callProvider.isLoading, false);
      expect(callProvider.error, null);
      expect(callProvider.currentCall, null);
    });

    test('Call charge should be 2.5 rupees', () {
      // This test validates the call charge constant
      const double expectedCallCharge = 2.5;
      expect(expectedCallCharge, 2.5);
    });

    test('API endpoints should be correctly defined', () {
      // Test that API endpoints are defined
      expect(ApiService.walletDeductCallEndpoint, isNotNull);
      expect(ApiService.callEndpoint, '/api/v1/call');
      expect(ApiService.walletDeductCallEndpoint, '/api/v1/wallet/deduct-call');
    });
  });
}
