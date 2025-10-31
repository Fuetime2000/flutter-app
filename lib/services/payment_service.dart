import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:flutter/services.dart';

/// A service class to handle Razorpay payment integration
/// Handles payment initialization, success, and error callbacks

class PaymentService {
  static final _razorpay = Razorpay();
  static Function(PaymentSuccessResponse)? _onSuccess;
  static Function(PaymentFailureResponse)? _onError;
  static Function(ExternalWalletResponse)? _onExternalWallet;

  static void init({
    required Function(PaymentSuccessResponse) onSuccess,
    required Function(PaymentFailureResponse) onError,
    Function(ExternalWalletResponse)? onExternalWallet,
  }) {
    _onSuccess = onSuccess;
    _onError = onError;
    _onExternalWallet = onExternalWallet;

    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  static void _handlePaymentSuccess(PaymentSuccessResponse response) {
    if (_onSuccess != null) {
      _onSuccess!(response);
    }
  }

  static void _handlePaymentError(PaymentFailureResponse response) {
    if (_onError != null) {
      _onError!(response);
    }
  }

  static void _handleExternalWallet(ExternalWalletResponse response) {
    if (_onExternalWallet != null) {
      _onExternalWallet!(response);
    }
  }

  static Future<void> openCheckout({
    required String keyId,
    required String orderId,
    required String amount,
    required String name,
    required String description,
    required String prefillContact,
    required String prefillEmail,
  }) async {
    try {
      var options = {
        'key': keyId,
        'amount': amount,
        'name': name,
        'description': description,
        'order_id': orderId,
        'prefill': {
          'contact': prefillContact,
          'email': prefillEmail,
        },
        'theme': {
          'color': '#007bff',
          'backdrop_color': '#f5f5f5',
        },
        'retry': {
          'enabled': true,
          'max_count': 3,
        },
      };

      _razorpay.open(options);
    } on PlatformException catch (e) {
      debugPrint('Razorpay PlatformException: ${e.toString()}');
      _onError?.call(PaymentFailureResponse(
        -1, // code
        e.message ?? 'Unknown error occurred', // message
        {
          'error': {
            'code': 'PAYMENT_ERROR',
            'description': e.message ?? 'Unknown error occurred',
          },
        } // response
      ));
    } catch (e) {
      debugPrint('Razorpay Error: ${e.toString()}');
      _onError?.call(PaymentFailureResponse(
        -1, // code
        'Failed to open Razorpay checkout', // message
        {
          'error': {
            'code': 'PAYMENT_INIT_ERROR',
            'description': 'Failed to initialize payment',
          },
        } // response
      ));
    }
  }

  static void dispose() {
    _razorpay.clear();
  }
}
