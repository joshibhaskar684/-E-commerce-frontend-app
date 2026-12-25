import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../models/payment.dart';
import '../services/order_service.dart';
import '../services/payment_service.dart';

/// What the checkout is doing right now (drives the button label).
enum CheckoutStage {
  idle(''),
  creatingOrder('Creating your order...'),
  initiatingPayment('Opening secure payment...'),
  awaitingRazorpay('Complete payment in the Razorpay window...'),
  verifyingPayment('Verifying payment...'),
  placingCod('Placing your order...');

  const CheckoutStage(this.label);
  final String label;
}

/// Checkout state that must survive leaving the checkout screen — the app
/// version of the website's CheckOutReducer (src/redux-store/checkout).
///
/// It remembers the backend order created for the current cart and the
/// Razorpay payment started for it, so a retry reuses them instead of
/// creating duplicates. [orderKey] says what the order was built from
/// (address, COD/online, coupon, items); a different key means a new order.
class CheckoutProvider extends ChangeNotifier {
  CheckoutProvider({OrderService? orders, PaymentService? payments})
      : _orders = orders ?? OrderService(),
        _payments = payments ?? PaymentService();

  static const confirmAttempts = 5;
  static const confirmInterval = Duration(seconds: 3);

  final OrderService _orders;
  final PaymentService _payments;

  Order? _order;
  String? _orderKey;
  PaymentInfo? _payment;
  CheckoutStage _stage = CheckoutStage.idle;
  bool _loggedIn = false;

  Order? get order => _order;
  String? get orderKey => _orderKey;
  PaymentInfo? get payment => _payment;
  CheckoutStage get stage => _stage;
  bool get busy => _stage != CheckoutStage.idle;

  set stage(CheckoutStage value) {
    if (_stage == value) return;
    _stage = value;
    notifyListeners();
  }

  void onAuthChanged(bool loggedIn) {
    if (loggedIn == _loggedIn) return;
    _loggedIn = loggedIn;
    if (!loggedIn) scheduleMicrotask(reset);
  }

  /// Forget the current checkout (after success, or on logout).
  void reset() {
    _order = null;
    _orderKey = null;
    _payment = null;
    _stage = CheckoutStage.idle;
    notifyListeners();
  }

  /// Website: a finished order left over from an earlier visit must not be reused.
  void discardFinished() {
    final o = _order;
    if (o != null && (o.isPaid || o.isCod)) reset();
  }

  /// An order that was created but not paid yet.
  static bool isUnpaid(Order? o) => o != null && o.orderStatus == 'PLACED' && o.paymentStatus != 'SUCCESS';

  /// Online order from an earlier attempt that can be paid with "Retry payment".
  bool hasPendingPayment(String key) {
    final o = _order;
    return isUnpaid(o) && !o!.isCod && _orderKey == key && _payment?.orderId == o.id;
  }

  /// Reuses the unpaid order built from the same [key], otherwise cancels it
  /// (quietly) and creates a new one with [body] (CreateOrderRequestDTO).
  Future<Order> ensureOrder({required String key, required Map<String, dynamic> body}) async {
    final current = _order;
    if (isUnpaid(current) && _orderKey == key) return current!;

    // Cash on Delivery keeps its own "Placing your order..." label.
    if (stage != CheckoutStage.placingCod) stage = CheckoutStage.creatingOrder;
    if (isUnpaid(current)) {
      try {
        await _orders.cancelOrder(current!.id, remarks: 'Replaced by an updated checkout');
      } catch (_) {
        // Website ignores this error too: the new order is what matters.
      }
    }
    final created = await _orders.createOrder(body);
    _order = created;
    _orderKey = key;
    _payment = null;
    notifyListeners();
    return created;
  }

  /// The backend keeps one payment per order, so a retry reuses the Razorpay
  /// order created the first time.
  Future<PaymentInfo> ensurePayment(Order order, PayOption method) async {
    final existing = _payment;
    if (existing != null && existing.orderId == order.id && (existing.gatewayOrderId ?? '').isNotEmpty) {
      return existing;
    }
    stage = CheckoutStage.initiatingPayment;
    final payment = await _payments.initiate(orderId: order.id, method: method);
    _payment = payment;
    notifyListeners();
    return payment;
  }

  /// POST /payment/verify. Returns true when the backend accepted it.
  Future<bool> verify({
    required Order order,
    required PayOption method,
    required String? razorpayOrderId,
    required String? razorpayPaymentId,
    required String? razorpaySignature,
  }) async {
    stage = CheckoutStage.verifyingPayment;
    try {
      await _payments.verify(
        orderId: order.id,
        razorpayOrderId: razorpayOrderId,
        razorpayPaymentId: razorpayPaymentId,
        razorpaySignature: razorpaySignature,
        method: method,
      );
      await refreshOrder();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// GET /payment/poll/{orderId} once; refreshes the order when paid.
  Future<String?> pollOnce(String orderId) async {
    final status = await _payments.pollStatus(orderId);
    if (status == 'SUCCESS') await refreshOrder();
    return status;
  }

  /// Website waitForPaymentConfirmation: up to 5 polls, 3 s apart, until the
  /// payment is SUCCESS or FAILED. Returns null if still unknown.
  Future<String?> waitForConfirmation(String orderId, {bool Function()? stillWanted}) async {
    for (var attempt = 0; attempt < confirmAttempts; attempt++) {
      final status = await pollOnce(orderId);
      if (status == 'SUCCESS' || status == 'FAILED') return status;
      if (stillWanted != null && !stillWanted()) return null;
      await Future<void>.delayed(confirmInterval);
    }
    return null;
  }

  /// Re-reads the order so the success screen shows the status the backend
  /// set (e.g. CONFIRMED after payment).
  Future<void> refreshOrder() async {
    final o = _order;
    if (o == null) return;
    try {
      _order = await _orders.getOrder(o.id);
      notifyListeners();
    } catch (_) {
      // Keep the copy we have.
    }
  }
}
