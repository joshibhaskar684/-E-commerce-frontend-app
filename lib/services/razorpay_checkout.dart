import 'dart:async';
import 'dart:convert';

import 'package:razorpay_flutter/razorpay_flutter.dart';

/// What happened in the Razorpay window.
sealed class RazorpayResult {
  const RazorpayResult();
}

/// Paid. The three values must be sent to POST /payment/verify.
class RazorpaySuccess extends RazorpayResult {
  const RazorpaySuccess({this.paymentId, this.orderId, this.signature});
  final String? paymentId;
  final String? orderId;
  final String? signature;
}

/// Closed by the user, or failed (network, invalid options …).
class RazorpayFailure extends RazorpayResult {
  const RazorpayFailure({required this.code, required this.message});
  final int? code;
  final String message;

  /// The user closed the window (website: modal.ondismiss).
  bool get cancelled => code == Razorpay.PAYMENT_CANCELLED;
}

/// The user picked a wallet that Razorpay hands over to another app.
class RazorpayExternalWallet extends RazorpayResult {
  const RazorpayExternalWallet(this.walletName);
  final String? walletName;
}

/// Opens Razorpay Checkout (official `razorpay_flutter` plugin) and turns its
/// three callbacks into one Future — the app version of the website's
/// `new window.Razorpay({...}).open()` in account/checkout/page.jsx.
class RazorpayCheckout {
  const RazorpayCheckout();

  Future<RazorpayResult> open(Map<String, dynamic> options) {
    final razorpay = Razorpay();
    final completer = Completer<RazorpayResult>();

    void finish(RazorpayResult result) {
      if (completer.isCompleted) return;
      completer.complete(result);
      // Clear outside the event callback that is running right now.
      scheduleMicrotask(razorpay.clear);
    }

    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      finish(RazorpaySuccess(paymentId: r.paymentId, orderId: r.orderId, signature: r.signature));
    });
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      finish(RazorpayFailure(code: r.code, message: _readableError(r.message)));
    });
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) {
      finish(RazorpayExternalWallet(r.walletName));
    });

    try {
      razorpay.open(options);
    } catch (e) {
      finish(const RazorpayFailure(
        code: Razorpay.UNKNOWN_ERROR,
        message: 'Could not load the payment window. Check your connection and try again.',
      ));
    }
    return completer.future;
  }

  /// The Android SDK often returns a JSON string such as
  /// {"error":{"description":"Payment processing cancelled by user", …}}.
  static String _readableError(String? raw) {
    const fallback = 'Payment failed. Please try again or use another method.';
    if (raw == null || raw.trim().isEmpty) return fallback;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final error = decoded['error'];
        final description = error is Map ? error['description'] : decoded['description'];
        if (description is String && description.trim().isNotEmpty) return description.trim();
      }
    } catch (_) {
      // Not JSON: use the text as it is.
    }
    return raw.trim();
  }
}
