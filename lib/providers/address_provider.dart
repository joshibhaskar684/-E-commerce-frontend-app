import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/address.dart';
import '../services/order_service.dart';

/// Thrown when a new address does not pass the website's checks.
class AddressException implements Exception {
  AddressException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Saved delivery addresses — the app version of
/// `src/redux-store/address/action.js`.
///
/// The backend has no address API, so addresses are kept on the phone under
/// `saved_addresses_<userId>` and merged with the addresses of the user's
/// past orders (GET /order/user), exactly like the website.
class AddressProvider extends ChangeNotifier {
  AddressProvider(this._prefs, {OrderService? orders}) : _orders = orders ?? OrderService();

  final SharedPreferences _prefs;
  final OrderService _orders;

  String? _userId;
  List<SavedAddress> _addresses = [];
  bool _loading = false;
  bool _loaded = false;

  List<SavedAddress> get addresses => List.unmodifiable(_addresses);
  bool get loading => _loading;

  /// True after [load] finished once for the current user.
  bool get loaded => _loaded;

  SavedAddress? get defaultAddress {
    for (final a in _addresses) {
      if (a.isDefault) return a;
    }
    return _addresses.isEmpty ? null : _addresses.first;
  }

  SavedAddress? byId(String? id) {
    for (final a in _addresses) {
      if (a.id == id) return a;
    }
    return null;
  }

  String get _key => 'saved_addresses_$_userId';

  void onAuthChanged(String? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _addresses = userId == null ? [] : _read();
    _loaded = false;
    scheduleMicrotask(notifyListeners);
  }

  List<SavedAddress> _read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e)))
          .where((a) => a.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  void _write(List<SavedAddress> list) {
    if (_userId == null) return;
    _prefs.setString(_key, jsonEncode(list.map((a) => a.toJson()).toList()));
  }

  /// Default address first.
  static List<SavedAddress> _sorted(List<SavedAddress> list) =>
      [...list]..sort((a, b) => (b.isDefault ? 1 : 0) - (a.isDefault ? 1 : 0));

  /// GetAddresses: stored addresses + new ones found in past orders.
  Future<List<SavedAddress>> load() async {
    if (_userId == null) return const [];
    _loading = true;
    notifyListeners();
    try {
      final stored = _read();
      final known = stored.map((a) => a.dedupeKey).toSet();
      final fromOrders = <SavedAddress>[];
      try {
        final orders = await _orders.getMyOrders();
        final stamp = DateTime.now().millisecondsSinceEpoch;
        for (final o in orders) {
          if (!o.address.isUsable) continue;
          final candidate = SavedAddress.fromOrder(o.address, 'addr-order-$stamp-${fromOrders.length}');
          if (known.add(candidate.dedupeKey)) fromOrders.add(candidate);
        }
      } catch (_) {
        // Past orders are optional here (website ignores this error too).
      }

      var all = [...stored, ...fromOrders];
      if (all.isNotEmpty && !all.any((a) => a.isDefault)) {
        all = [for (var i = 0; i < all.length; i++) all[i].copyWith(isDefault: i == 0)];
      }
      all = _sorted(all);
      if (fromOrders.isNotEmpty) _write(all);
      _addresses = all;
      _loaded = true;
      return all;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// AddAddress — validates like the website and saves it (first address
  /// becomes the default). Throws [AddressException] with the website message.
  SavedAddress add({
    required String fullName,
    required String phoneNumber,
    required String pincode,
    required String houseNumber,
    required String street,
    required String city,
    required String state,
    String landmark = '',
    String addressType = 'HOME',
    bool makeDefault = false,
  }) {
    if (_userId == null) throw AddressException('Please log in first');
    final required = [fullName, phoneNumber, pincode, houseNumber, street, city, state];
    if (required.any((v) => v.trim().isEmpty)) {
      throw AddressException('Please fill all required address fields');
    }
    if (!RegExp(r'^\d{10}$').hasMatch(phoneNumber.trim())) {
      throw AddressException('Please enter a valid 10-digit mobile number');
    }
    if (!RegExp(r'^\d{6}$').hasMatch(pincode.trim())) {
      throw AddressException('Please enter a valid 6-digit pincode');
    }

    final existing = _read();
    final isDefault = existing.isEmpty || makeDefault;
    final address = SavedAddress(
      id: 'addr-${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim(),
      phoneNumber: phoneNumber.trim(),
      houseNumber: houseNumber.trim(),
      street: street.trim(),
      landmark: landmark.trim(),
      city: city.trim(),
      state: state,
      pincode: pincode.trim(),
      addressType: addressType,
      isDefault: isDefault,
    );
    final updated = _sorted([
      address,
      ...existing.map((a) => isDefault ? a.copyWith(isDefault: false) : a),
    ]);
    _write(updated);
    _addresses = updated;
    notifyListeners();
    return address;
  }

  /// RemoveAddress — picks a new default when the default one is removed.
  void remove(String id) {
    var updated = _read().where((a) => a.id != id).toList();
    if (updated.isNotEmpty && !updated.any((a) => a.isDefault)) {
      updated = [for (var i = 0; i < updated.length; i++) updated[i].copyWith(isDefault: i == 0)];
    }
    _write(updated);
    _addresses = _sorted(updated);
    notifyListeners();
  }
}
