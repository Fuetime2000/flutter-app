import 'package:flutter/material.dart';
import 'package:fuetime_app/services/payment_service.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class PaymentScreen extends StatefulWidget {
  final String orderId;
  final String amount;
  final String name;
  final String description;
  final String contact;
  final String email;
  final String razorpayKey;

  const PaymentScreen({
    Key? key,
    required this.orderId,
    required this.amount,
    required this.name,
    required this.description,
    required this.contact,
    required this.email,
    required this.razorpayKey,
  }) : super(key: key);

  @override
  _PaymentScreenState createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializePayment();
  }

  @override
  void dispose() {
    PaymentService.dispose();
    super.dispose();
  }

  void _initializePayment() {
    PaymentService.init(
      onSuccess: (PaymentSuccessResponse response) => _handlePaymentSuccess(response),
      onError: (PaymentFailureResponse response) => _handlePaymentError(response),
      onExternalWallet: (ExternalWalletResponse response) => _handleExternalWallet(response),
    );

    // Small delay to ensure the WebView is properly initialized
    Future.delayed(const Duration(milliseconds: 500), _startPayment);
  }

  void _startPayment() {
    try {
      setState(() => _isLoading = false);
      PaymentService.openCheckout(
        keyId: widget.razorpayKey,
        orderId: widget.orderId,
        amount: widget.amount,
        name: widget.name,
        description: widget.description,
        prefillContact: widget.contact,
        prefillEmail: widget.email,
      );
    } catch (e) {
      setState(() {
        _error = 'Failed to initialize payment: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    Navigator.of(context).pop(true); // Return success
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    Navigator.of(context).pop(false); // Return failure
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    // Handle external wallet redirection if needed
    debugPrint('External wallet selected: ${response.walletName}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Payment'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : const Center(child: Text('Opening payment gateway...')),
    );
  }
}

// Helper function to show payment screen and wait for result
Future<bool> showPaymentScreen({
  required BuildContext context,
  required String orderId,
  required String amount,
  required String name,
  required String description,
  required String contact,
  required String email,
  required String razorpayKey,
}) async {
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (context) => PaymentScreen(
        orderId: orderId,
        amount: amount,
        name: name,
        description: description,
        contact: contact,
        email: email,
        razorpayKey: razorpayKey,
      ),
    ),
  );
  
  return result ?? false;
}
