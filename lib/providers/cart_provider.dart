import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/cart.dart';
import '../models/product.dart';
import '../services/cart_service.dart';
import '../services/product_service.dart';

/// Website `sanitizeError` (src/redux-store/cart/action.js): turns backend
/// cart errors into the same short messages the website shows.
String cartErrorMessage(Object error, String fallback) {
  if (error is! ApiException) return fallback;
  if (error.isNetworkError) return error.message;
  if (error.statusCode == 401 || error.statusCode == 403) {
    return 'Your session has expired. Please log in again.';
  }
  final raw = error.message;
  final lower = raw.toLowerCase();
  if (lower.contains('insufficient') || lower.contains('stock')) {
    return 'Cannot add more. Maximum available product stock reached.';
  }
  if (raw.contains('Exception') ||
      raw.contains('cannot be cast') ||
      raw.contains('UserPrincipal') ||
      raw.contains('Internal Server Error')) {
    return 'Session invalid. Please log in again.';
  }
  return raw.isEmpty ? fallback : raw;
}

/// Cart state backed by CartService (the website's CartReducer + cart page).
///
/// * Reloads automatically when the user logs in and clears on logout.
/// * Knows each product's stock (GET /products/{id}) so "+" stops at the limit.
/// * Quantity taps update the screen at once and are sent to the backend
///   600 ms after the last tap (one PUT instead of one per tap), like the
///   website cart page. Failures roll back and reload the cart.
class CartProvider extends ChangeNotifier {
  CartProvider({CartService? service, ProductService? products})
      : _service = service ?? CartService(),
        _products = products ?? ProductService();

  static const _debounce = Duration(milliseconds: 600);

  final CartService _service;
  final ProductService _products;

  Cart? _cart; // what the screen shows (may include unsaved changes)
  bool _loading = false;
  String? _error;
  bool _loggedIn = false;
  final Set<String> _busy = {};
  final Set<String> _syncing = {};
  final Map<String, int> _stock = {};
  final Set<String> _stockTried = {}; // asked once per session, even if it failed
  final Map<String, int> _pending = {};
  final Map<String, Timer> _timers = {};
  final Map<String, int> _beforeEdit = {};
  final _messages = StreamController<String>.broadcast();

  Cart? get cart => _cart;
  bool get loading => _loading;
  String? get error => _error;

  /// Number of different products (website navbar count).
  int get count => _cart?.distinctCount ?? 0;

  /// Total units across all products.
  int get unitCount => _cart?.itemCount ?? 0;

  int quantityOf(String productId) => _cart?.itemOf(productId)?.quantity ?? 0;
  bool isBusy(String productId) => _busy.contains(productId);

  /// True while a quantity change waits to be saved ("Saving..." label).
  bool isSyncing(String productId) => _syncing.contains(productId);
  bool get hasUnsavedChanges => _pending.isNotEmpty || _syncing.isNotEmpty;
  bool contains(String productId) => _cart?.contains(productId) ?? false;

  /// Available stock of a product, when known.
  int? stockOf(String productId) => _stock[productId];

  /// Messages produced in the background (failed delayed saves). The cart
  /// screen shows them as snack bars.
  Stream<String> get messages => _messages.stream;

  /// Wired to AuthProvider through ChangeNotifierProxyProvider in app.dart.
  void onAuthChanged(bool loggedIn) {
    if (loggedIn == _loggedIn) return;
    _loggedIn = loggedIn;
    if (loggedIn) {
      scheduleMicrotask(fetch);
    } else {
      _cancelTimers();
      _cart = null;
      _error = null;
      _stock.clear();
      _stockTried.clear();
      scheduleMicrotask(notifyListeners);
    }
  }

  /// GetCartRequest → GET /cart
  Future<void> fetch() async {
    if (!_loggedIn) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _applyServerCart(await _service.getCart());
    } on ApiException catch (e) {
      _error = cartErrorMessage(e, 'Failed to load cart.');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Website cart page: GET /products/{id} for every item whose stock is
  /// unknown, so the "+" button can stop at the available quantity.
  Future<void> loadStock() async {
    final missing = (_cart?.items ?? const <CartItem>[])
        .map((i) => i.productId)
        .where((id) => id.isNotEmpty && !_stock.containsKey(id) && !_stockTried.contains(id))
        .toList();
    if (missing.isEmpty) return;
    _stockTried.addAll(missing);
    await Future.wait(missing.map((id) async {
      try {
        final p = await _products.getProductDetails(id);
        if (p.quantity != null) _stock[id] = p.quantity!;
      } catch (_) {
        // Unknown stock just means no limit is shown (website does the same).
      }
    }));
    notifyListeners();
  }

  void rememberStock(String productId, int? quantity) {
    if (quantity != null) _stock[productId] = quantity;
  }

  /// POST /cart/item/add — throws [ApiException] with the website message.
  Future<void> add(ProductDetail product, {int quantity = 1}) {
    rememberStock(product.id, product.quantity);
    return addProduct(
      productId: product.id,
      name: product.name,
      image: product.primaryImage,
      price: product.price,
      quantity: quantity,
    );
  }

  /// Same call with plain fields — "Buy again" on orders and "Move to cart"
  /// on the wishlist (website: AddToCartRequest with quantity 1).
  Future<void> addProduct({
    required String productId,
    required String name,
    String? image,
    double? price,
    int quantity = 1,
  }) =>
      _run(
        productId,
        () => _service.addItem(
          productId: productId,
          quantity: quantity,
          productName: name,
          productImage: image,
          price: price,
        ),
        'Failed to add item to cart. Please try again.',
      );

  /// PUT /cart/item right away (product page stepper). Quantity 0 removes.
  Future<void> updateQuantity(String productId, int quantity) async {
    if (quantity < 1) return remove(productId);
    await _run(
      productId,
      () => _service.updateQuantity(productId: productId, quantity: quantity),
      'Failed to update item quantity',
    );
  }

  /// Cart page +/− buttons: instant update, saved after a short pause.
  /// Returns a warning to show (e.g. the stock limit), or null.
  String? changeQuantity(String productId, int delta) {
    final item = _cart?.itemOf(productId);
    if (item == null) return null;
    final max = _stock[productId];
    final current = _pending[productId] ?? item.quantity;
    if (delta > 0 && max != null && current >= max) {
      return 'Cannot add more. Only $max items available in stock.';
    }
    var next = current + delta;
    if (max != null && next > max) next = max;

    if (next < 1) {
      _timers.remove(productId)?.cancel();
      _pending.remove(productId);
      _syncing.remove(productId);
      remove(productId).catchError((Object e) => _messages.add(cartErrorMessage(e, 'Failed to remove item from cart')));
      return null;
    }

    _beforeEdit.putIfAbsent(productId, () => item.quantity);
    _pending[productId] = next;
    _cart = _cart!.withQuantity(productId, next);
    _syncing.add(productId);
    notifyListeners();

    _timers[productId]?.cancel();
    _timers[productId] = Timer(_debounce, () => _commit(productId));
    return null;
  }

  Future<void> _commit(String productId) async {
    _timers.remove(productId);
    final quantity = _pending.remove(productId);
    final before = _beforeEdit.remove(productId);
    if (quantity == null) return;
    try {
      _applyServerCart(await _service.updateQuantity(productId: productId, quantity: quantity));
    } on ApiException catch (e) {
      final message = cartErrorMessage(e, 'Failed to update item quantity');
      // Stock error: the last saved quantity is the most we can have.
      if (message.contains('stock') && before != null) _stock[productId] = before;
      _messages.add(message);
      await fetch(); // roll back to what the server really has
    } finally {
      _syncing.remove(productId);
      notifyListeners();
    }
  }

  /// Sends every waiting quantity change now (before checkout).
  Future<void> flushPending() async {
    final ids = _pending.keys.toList();
    for (final id in ids) {
      _timers.remove(id)?.cancel();
    }
    await Future.wait(ids.map(_commit));
  }

  /// DELETE /cart/item/{productId} — removed from the screen at once,
  /// restored if the backend refuses.
  Future<void> remove(String productId) async {
    _timers.remove(productId)?.cancel();
    _pending.remove(productId);
    _syncing.remove(productId);
    final previous = _cart;
    if (_cart != null) _cart = _cart!.withQuantity(productId, 0);
    _busy.add(productId);
    notifyListeners();
    try {
      _applyServerCart(await _service.removeItem(productId));
    } on ApiException catch (e) {
      _cart = previous;
      throw ApiException(cartErrorMessage(e, 'Failed to remove item from cart'), statusCode: e.statusCode);
    } finally {
      _busy.remove(productId);
      notifyListeners();
    }
  }

  /// DELETE /cart/clear
  Future<void> clear() async {
    _cancelTimers();
    await _run('*', _service.clearCart, 'Failed to clear cart');
  }

  Future<void> _run(String key, Future<Cart> Function() action, String fallback) async {
    _busy.add(key);
    notifyListeners();
    try {
      _applyServerCart(await action());
      _error = null;
    } on ApiException catch (e) {
      throw ApiException(cartErrorMessage(e, fallback), statusCode: e.statusCode, isNetworkError: e.isNetworkError);
    } finally {
      _busy.remove(key);
      notifyListeners();
    }
  }

  /// Uses the cart the server sent, keeping quantity changes that are still
  /// waiting to be saved.
  void _applyServerCart(Cart server) {
    var cart = server;
    _pending.forEach((id, qty) {
      if (cart.contains(id)) cart = cart.withQuantity(id, qty);
    });
    _cart = cart;
  }

  void _cancelTimers() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _pending.clear();
    _syncing.clear();
    _beforeEdit.clear();
  }

  @override
  void dispose() {
    _cancelTimers();
    _messages.close();
    super.dispose();
  }
}
