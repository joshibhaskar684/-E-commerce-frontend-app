import '../config/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/payment.dart';
import 'order_service.dart';

/// Payment endpoints (backend PaymentController, @RequestMapping("/payment")).
///
/// Website counterpart: InitiatePayment / VerifyPayment / PollPaymentStatus in
/// `src/redux-store/checkout/action.js`. The money itself is collected by
/// Razorpay Checkout (see [RazorpayCheckout]); these calls create the
/// Razorpay order and check its signature on the backend.
class PaymentService {
  PaymentService({ApiClient? client}) : _api = client ?? ApiClient.instance;
  final ApiClient _api;

  /// POST /payment/initiate — creates the Razorpay order for a backend order.
  /// Call it once per order: the backend stores one payment per order, so a
  /// retry must reuse the returned payment.
  Future<PaymentInfo> initiate({required String orderId, required PayOption method}) async {
    try {
      final data = await _api.post(ApiEndpoints.paymentInitiate, data: {
        'orderId': orderId,
        'paymentMethod': method.backend,
        'currency': 'INR',
      });
      return PaymentInfo.fromJson(data);
    } on ApiException catch (e) {
      throw friendlyApiError(e, 'Could not start the payment. Please try again.');
    }
  }

  /// POST /payment/verify — sends Razorpay's success response to the backend
  /// for signature verification.
  Future<PaymentInfo> verify({
    required String orderId,
    required String? razorpayOrderId,
    required String? razorpayPaymentId,
    required String? razorpaySignature,
    required PayOption method,
  }) async {
    try {
      final data = await _api.post(ApiEndpoints.paymentVerify, data: {
        'orderId': orderId,
        'razorpayOrderId': razorpayOrderId,
        'razorpayPaymentId': razorpayPaymentId,
        'razorpaySignature': razorpaySignature,
        'paymentMethod': method.backend,
      });
      return PaymentInfo.fromJson(data);
    } on ApiException catch (e) {
      throw friendlyApiError(e, 'We could not verify your payment.');
    }
  }

  /// GET /payment/poll/{orderId} — latest payment status (SUCCESS, FAILED,
  /// PENDING …). Returns null when the status could not be read.
  Future<String?> pollStatus(String orderId) async {
    try {
      final data = await _api.get(ApiEndpoints.paymentPoll(orderId));
      if (data is Map) return data['paymentStatus']?.toString();
      return null;
    } on ApiException {
      return null;
    }
  }
}
