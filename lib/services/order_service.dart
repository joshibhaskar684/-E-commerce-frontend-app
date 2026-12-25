import '../config/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/order.dart';

/// Order endpoints (backend OrderController, @RequestMapping("/order")).
///
/// Website counterpart: `src/redux-store/Order/action.js` and
/// `CreateCheckoutOrder` in `src/redux-store/checkout/action.js`.
/// Every call needs the user to be logged in; [ApiClient] adds the token.
class OrderService {
  OrderService({ApiClient? client}) : _api = client ?? ApiClient.instance;
  final ApiClient _api;

  /// GET /order/user — the logged-in user's orders, newest first.
  Future<List<Order>> getMyOrders() async {
    final data = await _guard(() => _api.get(ApiEndpoints.myOrders), 'Failed to fetch orders');
    final orders = (data is List ? data : const [])
        .whereType<Map>()
        .map(Order.fromJson)
        .where((o) => o.id.isNotEmpty)
        .toList();
    orders.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return orders;
  }

  /// GET /order/{id}
  Future<Order> getOrder(String id) async =>
      Order.fromJson(await _guard(() => _api.get(ApiEndpoints.orderById(id)), 'Failed to fetch order details'));

  /// POST /order/{id}/cancel?remarks=…
  Future<Order> cancelOrder(String id, {String? remarks}) async => Order.fromJson(await _guard(
        () => _api.post(
          ApiEndpoints.cancelOrder(id),
          query: (remarks ?? '').trim().isEmpty ? null : {'remarks': remarks!.trim()},
        ),
        'Failed to cancel order',
      ));

  /// POST /order — body is the backend CreateOrderRequestDTO:
  /// {paymentMethod, discountAmount, shippingCharge, taxAmount,
  ///  addressSnapshot{…}, items[{productId, productName, productImages,
  ///  price, originalPrice, quantity, discountAmount, subtotal}]}
  Future<Order> createOrder(Map<String, dynamic> body) async => Order.fromJson(await _guard(
        () => _api.post(ApiEndpoints.orders, data: body),
        'Could not create your order. Please try again.',
      ));

  /// Same wording as the website's getApiErrorMessage().
  static Future<dynamic> _guard(Future<dynamic> Function() call, String fallback) async {
    try {
      return await call();
    } on ApiException catch (e) {
      throw friendlyApiError(e, fallback);
    }
  }
}

/// Website `getApiErrorMessage`: 401/403 → session expired, otherwise the
/// backend message, otherwise [fallback].
ApiException friendlyApiError(ApiException e, String fallback) {
  if (e.isNetworkError) return e;
  if (e.statusCode == 401 || e.statusCode == 403) {
    return ApiException('Your session has expired. Please log in again.', statusCode: e.statusCode);
  }
  final generic = e.message.startsWith('Something went wrong') ||
      e.message.startsWith('Server error') ||
      e.message.startsWith('Invalid request') ||
      e.message.startsWith('Not found on the server');
  return generic ? ApiException(fallback, statusCode: e.statusCode) : e;
}
