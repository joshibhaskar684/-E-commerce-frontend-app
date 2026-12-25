import '../core/utils/formatters.dart';

/// Payment choices on the checkout page (website: PAYMENT_OPTIONS / ONLINE_METHODS).
///
/// [backend] is the backend `PaymentMethod` enum value sent to /order and
/// /payment/*, [razorpayMethod] is the tab Razorpay Checkout opens on.
enum PayOption {
  upi('UPI', 'upi', 'UPI (Google Pay, PhonePe, Paytm, Any UPI)'),
  card('CREDIT_CARD', 'card', 'Credit / Debit / ATM Card'),
  netbanking('NET_BANKING', 'netbanking', 'Net Banking'),
  wallet('WALLET', 'wallet', 'Wallets'),
  cod('COD', null, 'Cash on Delivery');

  const PayOption(this.backend, this.razorpayMethod, this.title);

  final String backend;
  final String? razorpayMethod;
  final String title;

  bool get isOnline => this != PayOption.cod;

  static const online = [PayOption.upi, PayOption.card, PayOption.netbanking, PayOption.wallet];
}

/// Backend `PaymentResponseDTO` (POST /payment/initiate, POST /payment/verify).
class PaymentInfo {
  const PaymentInfo({
    this.id,
    this.orderId,
    this.orderNumber,
    this.gatewayOrderId,
    this.razorpayKeyId,
    this.totalAmount,
    this.currency = 'INR',
    this.paymentStatus,
    this.paymentMethod,
    this.failureReason,
  });

  final String? id;
  final String? orderId;
  final String? orderNumber;

  /// Razorpay order id ("order_XXXX") passed to Checkout as `order_id`.
  final String? gatewayOrderId;

  /// Public Razorpay key (rzp_test_… / rzp_live_…) configured in the backend.
  final String? razorpayKeyId;
  final double? totalAmount;
  final String currency;
  final String? paymentStatus;
  final String? paymentMethod;
  final String? failureReason;

  bool get canOpenCheckout => (razorpayKeyId ?? '').isNotEmpty && (gatewayOrderId ?? '').isNotEmpty;

  factory PaymentInfo.fromJson(dynamic json) {
    final j = json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
    return PaymentInfo(
      id: j['id']?.toString(),
      orderId: j['orderId']?.toString(),
      orderNumber: j['orderNumber']?.toString(),
      gatewayOrderId: j['gatewayOrderId']?.toString(),
      razorpayKeyId: j['razorpayKeyId']?.toString(),
      totalAmount: toDouble(j['totalAmount']),
      currency: (j['currency'] as String?) ?? 'INR',
      paymentStatus: j['paymentStatus']?.toString(),
      paymentMethod: j['paymentMethod']?.toString(),
      failureReason: j['failureReason']?.toString(),
    );
  }
}

/// A coupon applied at checkout (website: handleApplyCoupon).
class AppliedCoupon {
  const AppliedCoupon({required this.code, required this.discountAmount, required this.description});

  final String code;
  final double discountAmount;
  final String description;
}

class Coupons {
  Coupons._();

  /// Shown on the product page ("Coupons for this order").
  static const featured = [
    ('WELCOME10', '10% instant discount at checkout'),
    ('QUICK50', 'Flat ₹50 off your order'),
  ];

  static double round2(num v) => (v * 100).roundToDouble() / 100;

  /// Same rules as the website. Returns null for an unknown code.
  static AppliedCoupon? apply(String rawCode, double subTotal) {
    final code = rawCode.trim().toUpperCase();
    switch (code) {
      case 'QUICK50':
        return AppliedCoupon(
          code: code,
          discountAmount: round2(subTotal * 0.2 < 50 ? subTotal * 0.2 : 50),
          description: 'Flat ₹50 off on your order',
        );
      case 'WELCOME10':
        return AppliedCoupon(
          code: code,
          discountAmount: (subTotal * 0.1).roundToDouble(),
          description: '10% instant discount applied',
        );
      case 'FREESHIP':
        return const AppliedCoupon(code: 'FREESHIP', discountAmount: 0, description: 'Free Express Shipping unlocked');
      default:
        return null;
    }
  }
}
