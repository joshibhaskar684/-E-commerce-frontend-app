import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/formatters.dart';
import '../models/product.dart';

/// A product saved to the wishlist, with the prices from when it was saved
/// (website: AddToWishlist in src/redux-store/wishList/action.js).
class WishlistItem {
  const WishlistItem({
    required this.productId,
    required this.name,
    required this.addedAt,
    this.brand = '',
    this.image = '',
    this.price = 0,
    this.originalPrice = 0,
  });

  final String productId;
  final String name;
  final String brand;
  final String image;
  final double price;
  final double originalPrice;
  final DateTime addedAt;

  int get discount => discountPercent(price, originalPrice);
  double get savings => originalPrice > price ? originalPrice - price : 0;

  ProductSummary toSummary() => ProductSummary(
        id: productId,
        name: name,
        brand: brand.isEmpty ? null : brand,
        image: image.isEmpty ? null : image,
        price: price,
        originalPrice: originalPrice > 0 ? originalPrice : null,
      );

  factory WishlistItem.fromProduct(ProductSummary p) => WishlistItem(
        productId: p.id,
        name: p.name,
        brand: p.brand ?? '',
        image: p.image ?? '',
        price: p.price ?? 0,
        originalPrice: p.originalPrice ?? 0,
        addedAt: DateTime.now(),
      );

  factory WishlistItem.fromJson(Map<String, dynamic> j) => WishlistItem(
        // "id" is read too, for lists saved by older app versions.
        productId: '${j['productId'] ?? j['id'] ?? ''}',
        name: (j['name'] as String?) ?? 'Product',
        brand: (j['brand'] as String?) ?? '',
        image: (j['image'] as String?) ?? '',
        price: toDouble(j['price']) ?? 0,
        originalPrice: toDouble(j['originalPrice']) ?? 0,
        addedAt: DateTime.tryParse('${j['addedAt']}') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'brand': brand,
        'image': image,
        'price': price,
        'originalPrice': originalPrice,
        'addedAt': addedAt.toIso8601String(),
      };
}

/// Wishlist kept on the phone, one list per logged-in user.
///
/// The backend has no wishlist API, so — like the website — the list lives in
/// local storage under `wishlist_<userId>` and saving needs a login.
class WishlistProvider extends ChangeNotifier {
  WishlistProvider(this._prefs);

  static const _legacyKey = 'wishlist'; // app 1.0 kept one shared list here
  final SharedPreferences _prefs;

  String? _userId;
  List<WishlistItem> _items = [];

  bool get isActive => _userId != null;

  /// Newest first.
  List<WishlistItem> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool contains(String productId) => _items.any((i) => i.productId == productId);

  String get _key => 'wishlist_$_userId';

  /// Wired to AuthProvider in app.dart: loads the user's list on login and
  /// hides it on logout.
  void onAuthChanged(String? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _items = userId == null ? [] : _read();
    if (userId != null) _adoptLegacyList();
    scheduleMicrotask(notifyListeners);
  }

  List<WishlistItem> _read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => WishlistItem.fromJson(Map<String, dynamic>.from(e)))
          .where((i) => i.productId.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Moves the items saved before wishlists became per-user into this user's list.
  void _adoptLegacyList() {
    final raw = _prefs.getString(_legacyKey);
    if (raw == null) return;
    try {
      final legacy = (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => WishlistItem.fromJson(Map<String, dynamic>.from(e)))
          .where((i) => i.productId.isNotEmpty && !contains(i.productId));
      _items = [..._items, ...legacy];
      _save(notify: false);
    } catch (_) {
      // Unreadable old list: just drop it.
    }
    _prefs.remove(_legacyKey);
  }

  /// Saves a snapshot of the product (newest first). Returns false when no
  /// user is logged in (the screen asks for a login first).
  bool add(ProductSummary product) {
    if (_userId == null || product.id.isEmpty) return false;
    _items = [WishlistItem.fromProduct(product), ..._items.where((i) => i.productId != product.id)];
    _save();
    return true;
  }

  void remove(String productId) {
    final before = _items.length;
    _items = _items.where((i) => i.productId != productId).toList();
    if (_items.length != before) _save();
  }

  /// Returns true if the product is now in the wishlist.
  bool toggle(ProductSummary product) {
    if (contains(product.id)) {
      remove(product.id);
      return false;
    }
    return add(product);
  }

  void _save({bool notify = true}) {
    if (_userId != null) {
      _prefs.setString(_key, jsonEncode(_items.map((e) => e.toJson()).toList()));
    }
    if (notify) notifyListeners();
  }
}
