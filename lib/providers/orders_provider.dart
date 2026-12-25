import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/order.dart';
import '../services/order_service.dart';

/// The user's orders (website: OrderReducer + src/redux-store/Order/action.js).
///
/// Shared by the orders list and the order details screen, so a cancel on one
/// screen shows up on the other straight away.
class OrdersProvider extends ChangeNotifier {
  OrdersProvider({OrderService? service}) : _service = service ?? OrderService();

  final OrderService _service;

  List<Order> _orders = [];
  bool _loading = false;
  bool _loaded = false;
  ApiException? _error;
  bool _loggedIn = false;
  final Set<String> _cancelling = {};

  List<Order> get orders => List.unmodifiable(_orders);
  bool get loading => _loading;
  bool get loaded => _loaded;
  ApiException? get error => _error;
  bool isCancelling(String orderId) => _cancelling.contains(orderId);

  Order? byId(String id) {
    for (final o in _orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  void onAuthChanged(bool loggedIn) {
    if (loggedIn == _loggedIn) return;
    _loggedIn = loggedIn;
    if (!loggedIn) {
      _orders = [];
      _loaded = false;
      _error = null;
      scheduleMicrotask(notifyListeners);
    }
  }

  /// getOrderRequest → GET /order/user
  Future<void> fetch() async {
    if (!_loggedIn) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _orders = await _service.getMyOrders();
      _loaded = true;
    } on ApiException catch (e) {
      _error = e;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// getOrderDetailsByOrderId → GET /order/{id}; keeps the list in sync.
  Future<Order> fetchOne(String id) async {
    final order = await _service.getOrder(id);
    _upsert(order);
    return order;
  }

  /// cancelOrderRequest → POST /order/{id}/cancel?remarks=
  Future<Order> cancel(String id, {String? remarks}) async {
    _cancelling.add(id);
    notifyListeners();
    try {
      final order = await _service.cancelOrder(id, remarks: remarks);
      _upsert(order);
      return order;
    } finally {
      _cancelling.remove(id);
      notifyListeners();
    }
  }

  /// Puts a fresh copy of an order into the list (new orders go first).
  void _upsert(Order order) {
    if (order.id.isEmpty) return;
    final i = _orders.indexWhere((o) => o.id == order.id);
    if (i >= 0) {
      _orders = [..._orders]..[i] = order;
    } else {
      _orders = [order, ..._orders];
    }
    notifyListeners();
  }

  /// Called by checkout so a new order is listed without a reload.
  void remember(Order order) => _upsert(order);
}
