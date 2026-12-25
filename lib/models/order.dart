import 'package:intl/intl.dart';

import '../core/utils/formatters.dart';

/// Labels and rules copied from the website
/// (src/redux-store/Order/orderUtils.js), so both clients show the same words.
class OrderLabels {
  OrderLabels._();

  static const paymentMethods = {
    'UPI': 'UPI',
    'CREDIT_CARD': 'Card',
    'DEBIT_CARD': 'Debit Card',
    'NET_BANKING': 'Net Banking',
    'WALLET': 'Wallet',
    'COD': 'Cash on Delivery',
    'EMI': 'EMI',
  };

  static const paymentStatuses = {
    'CREATED': 'Payment pending',
    'INITIATED': 'Payment pending',
    'PENDING': 'Payment pending',
    'PROCESSING': 'Payment processing',
    'SUCCESS': 'Paid',
    'FAILED': 'Payment failed',
    'CANCELLED': 'Payment cancelled',
    'EXPIRED': 'Payment expired',
    'REFUND_PENDING': 'Refund pending',
    'PARTIALLY_REFUNDED': 'Partially refunded',
    'REFUNDED': 'Refunded',
  };

  static const orderStatuses = {
    'PLACED': 'Placed',
    'CONFIRMED': 'Confirmed',
    'PROCESSING': 'Processing',
    'PACKED': 'Packed',
    'SHIPPED': 'Shipped',
    'OUT_FOR_DELIVERY': 'Out for delivery',
    'DELIVERED': 'Delivered',
    'CANCELLED': 'Cancelled',
    'RETURN_REQUESTED': 'Return requested',
    'RETURN_APPROVED': 'Return approved',
    'RETURNED': 'Returned',
  };

  /// Forward delivery flow, used to work out which tracking steps are done.
  static const statusFlow = [
    'PLACED',
    'CONFIRMED',
    'PROCESSING',
    'PACKED',
    'SHIPPED',
    'OUT_FOR_DELIVERY',
    'DELIVERED',
  ];

  /// Statuses in which the customer may still cancel (before the parcel ships).
  static const cancellable = {'PLACED', 'CONFIRMED', 'PROCESSING', 'PACKED'};

  /// The website promises delivery 3 days after the order date.
  static const estimatedDeliveryDays = 3;

  static int rankOf(String? status) => statusFlow.indexOf(status ?? '');
}

/// "12 Aug 2026" — the website's toLocaleDateString("en-IN", {day, month: "short", year}).
String formatOrderDate(DateTime? date) => date == null ? '' : DateFormat('d MMM yyyy').format(date);

/// Backend `Instant` values arrive as ISO strings ("2026-08-12T10:15:30Z");
/// numbers (epoch seconds or millis) are accepted too, just in case.
DateTime? parseInstant(dynamic v) {
  if (v == null) return null;
  if (v is num) {
    final ms = v > 100000000000 ? v.toInt() : (v * 1000).round();
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
  return DateTime.tryParse(v.toString())?.toLocal();
}

String _str(dynamic v) => v == null ? '' : '$v'.trim();

/// Backend `OrderAddressSnapshotDTO` — the address copied into the order.
class OrderAddress {
  const OrderAddress({
    this.fullName = '',
    this.phoneNumber = '',
    this.alternatePhoneNumber = '',
    this.houseNumber = '',
    this.street = '',
    this.landmark = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.country = '',
    this.pincode = '',
    this.addressType = '',
    this.fullAddress = '',
  });

  final String fullName;
  final String phoneNumber;
  final String alternatePhoneNumber;
  final String houseNumber;
  final String street;
  final String landmark;
  final String city;
  final String district;
  final String state;
  final String country;
  final String pincode;
  final String addressType;
  final String fullAddress;

  factory OrderAddress.fromJson(Map<String, dynamic> j) => OrderAddress(
        fullName: _str(j['fullName']),
        phoneNumber: _str(j['phoneNumber']),
        alternatePhoneNumber: _str(j['alternatePhoneNumber']),
        houseNumber: _str(j['houseNumber']),
        street: _str(j['street']),
        landmark: _str(j['landmark']),
        city: _str(j['city']),
        district: _str(j['district']),
        state: _str(j['state']),
        country: _str(j['country']),
        pincode: _str(j['pincode']),
        addressType: _str(j['addressType']),
        fullAddress: _str(j['fullAddress']),
      );

  /// house, street, landmark (website: shippingAddress.street).
  String get streetLine => [houseNumber, street, landmark].where((s) => s.isNotEmpty).join(', ');

  /// "Flat 301, MG Road, New Delhi, Delhi NCR - 110001"
  String get oneLine {
    final parts = [houseNumber, street, city, state].where((s) => s.isNotEmpty).join(', ');
    return pincode.isEmpty ? parts : '$parts - $pincode';
  }

  /// Enough to deliver to (website: snapshots without these are ignored).
  bool get isUsable => fullName.isNotEmpty && phoneNumber.isNotEmpty && pincode.isNotEmpty;
}

/// Backend `OrderItemResponseDTO`.
class OrderItem {
  const OrderItem({
    required this.productId,
    this.id,
    this.productName,
    this.productImages = const [],
    this.color,
    this.price = 0,
    this.originalPrice,
    this.quantity = 1,
    this.discountAmount,
    this.subtotal,
  });

  final String? id;
  final String productId;
  final String? productName;
  final List<String> productImages;
  final String? color;
  final double price;
  final double? originalPrice;
  final int quantity;
  final double? discountAmount;
  final double? subtotal;

  String? get productImage => productImages.isEmpty ? null : productImages.first;
  String get name => (productName ?? '').trim().isEmpty ? 'Product' : productName!;
  double get lineTotal => subtotal ?? price * quantity;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        id: j['id']?.toString(),
        productId: _str(j['productId']),
        productName: j['productName'] as String?,
        productImages: (j['productImages'] as List?)
                ?.where((e) => e != null && '$e'.trim().isNotEmpty)
                .map((e) => '$e')
                .toList() ??
            const [],
        color: j['color'] as String?,
        price: toDouble(j['price']) ?? 0,
        originalPrice: toDouble(j['originalPrice']),
        quantity: toInt(j['quantity']) ?? 1,
        discountAmount: toDouble(j['discountAmount']),
        subtotal: toDouble(j['subtotal']),
      );
}

/// Backend `OrderStatusHistoryDTO`.
class OrderStatusEntry {
  const OrderStatusEntry({this.oldStatus, this.newStatus, this.remarks, this.updatedByRole, this.changedAt});

  final String? oldStatus;
  final String? newStatus;
  final String? remarks;
  final String? updatedByRole;
  final DateTime? changedAt;

  factory OrderStatusEntry.fromJson(Map<String, dynamic> j) => OrderStatusEntry(
        oldStatus: j['oldStatus'] as String?,
        newStatus: j['newStatus'] as String?,
        remarks: j['remarks'] as String?,
        updatedByRole: j['updatedByRole'] as String?,
        changedAt: parseInstant(j['changedAt']),
      );
}

/// Backend `OrderResponseDTO` plus the derived fields the website adds in
/// `normalizeOrder` (labels, awaitingPayment, canCancel, expected delivery …).
class Order {
  const Order({
    required this.id,
    this.orderNumber,
    this.userId,
    this.totalAmount,
    this.discountAmount,
    this.shippingCharge,
    this.taxAmount,
    this.finalAmount,
    this.orderStatus = '',
    this.paymentStatus = '',
    this.paymentMethod = '',
    this.paymentId,
    this.address = const OrderAddress(),
    this.items = const [],
    this.statusHistory = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? orderNumber;
  final int? userId;
  final double? totalAmount;
  final double? discountAmount;
  final double? shippingCharge;
  final double? taxAmount;
  final double? finalAmount;
  final String orderStatus;
  final String paymentStatus;
  final String paymentMethod;
  final String? paymentId;
  final OrderAddress address;
  final List<OrderItem> items;
  final List<OrderStatusEntry> statusHistory;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Order.fromJson(dynamic json) {
    final j = json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
    final snapshot = j['addressSnapshot'];
    return Order(
      id: _str(j['id']),
      orderNumber: j['orderNumber']?.toString(),
      userId: toInt(j['userId']),
      totalAmount: toDouble(j['totalAmount']),
      discountAmount: toDouble(j['discountAmount']),
      shippingCharge: toDouble(j['shippingCharge']),
      taxAmount: toDouble(j['taxAmount']),
      finalAmount: toDouble(j['finalAmount']),
      orderStatus: _str(j['orderStatus']).toUpperCase(),
      paymentStatus: _str(j['paymentStatus']).toUpperCase(),
      paymentMethod: _str(j['paymentMethod']).toUpperCase(),
      paymentId: j['paymentId']?.toString(),
      address: snapshot is Map ? OrderAddress.fromJson(Map<String, dynamic>.from(snapshot)) : const OrderAddress(),
      items: (j['items'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      statusHistory: (j['statusHistory'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => OrderStatusEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      createdAt: parseInstant(j['createdAt']),
      updatedAt: parseInstant(j['updatedAt']),
    );
  }

  /// "#ORD-1234" style number shown everywhere (falls back to the id).
  String get displayNumber => (orderNumber ?? '').isNotEmpty ? orderNumber! : id;

  bool get isCod => paymentMethod == 'COD';
  bool get isPaid => paymentStatus == 'SUCCESS';
  bool get isCancelled => orderStatus == 'CANCELLED';
  bool get isDelivered => orderStatus == 'DELIVERED';

  /// Online order that was created but never paid for.
  bool get awaitingPayment => !isCod && !isPaid && orderStatus == 'PLACED';
  bool get canCancel => OrderLabels.cancellable.contains(orderStatus);

  String get statusLabel => OrderLabels.orderStatuses[orderStatus] ?? (orderStatus.isEmpty ? '—' : orderStatus);
  String get paymentMethodLabel =>
      OrderLabels.paymentMethods[paymentMethod] ?? (paymentMethod.isEmpty ? '—' : paymentMethod);
  String get paymentStatusLabel => isCod && !isPaid
      ? 'Pay on delivery'
      : OrderLabels.paymentStatuses[paymentStatus] ?? (paymentStatus.isEmpty ? '—' : paymentStatus);

  int get statusRank => OrderLabels.rankOf(orderStatus);
  int get itemCount => items.fold(0, (sum, i) => sum + i.quantity);

  // Summary (website: normalizeOrder().summary)
  double get subTotal => totalAmount ?? 0;
  double get discount => discountAmount ?? 0;
  double get deliveryFee => shippingCharge ?? 0;
  double get tax => taxAmount ?? 0;
  double get payable => finalAmount ?? totalAmount ?? 0;

  DateTime? get expectedDeliveryDate =>
      createdAt?.add(const Duration(days: OrderLabels.estimatedDeliveryDays));
  String? get expectedDelivery => createdAt == null ? null : formatOrderDate(expectedDeliveryDate);

  OrderStatusEntry? _lastEntry(String status) {
    for (final e in statusHistory.reversed) {
      if (e.newStatus == status) return e;
    }
    return null;
  }

  DateTime? get deliveredAt => _lastEntry('DELIVERED')?.changedAt;
  String? get deliveredDate => deliveredAt == null ? null : formatOrderDate(deliveredAt);

  /// When and why the order was cancelled (shown on the details page).
  OrderStatusEntry? get cancelEntry => _lastEntry('CANCELLED');

  /// Date a status was reached, from the history (null if never reached).
  DateTime? reachedAt(String status) => status == 'PLACED' ? createdAt : _lastEntry(status)?.changedAt;
}
