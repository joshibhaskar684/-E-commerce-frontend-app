import 'package:flutter_test/flutter_test.dart';
import 'package:quick/core/network/api_exception.dart';
import 'package:quick/data/policies.dart';
import 'package:quick/data/sample_reviews.dart';
import 'package:quick/models/address.dart';
import 'package:quick/models/cart.dart';
import 'package:quick/models/order.dart';
import 'package:quick/models/payment.dart';
import 'package:quick/models/product.dart';
import 'package:quick/models/review.dart';
import 'package:quick/providers/cart_provider.dart';
import 'package:quick/screens/products/product_filter_sheet.dart';

/// Logic copied from the website (checkout coupons, cart messages, orders,
/// reviews), checked without a backend.
void main() {
  group('coupons (website checkout rules)', () {
    test('QUICK50 is 20% of the subtotal, at most ₹50', () {
      expect(Coupons.apply('quick50', 1000)!.discountAmount, 50);
      expect(Coupons.apply(' QUICK50 ', 100)!.discountAmount, 20);
    });

    test('WELCOME10 is 10% rounded to the rupee', () {
      expect(Coupons.apply('WELCOME10', 1234)!.discountAmount, 123);
    });

    test('FREESHIP gives no discount, unknown codes are rejected', () {
      expect(Coupons.apply('FREESHIP', 500)!.discountAmount, 0);
      expect(Coupons.apply('SAVE99', 500), isNull);
    });
  });

  group('cart', () {
    final cart = Cart.fromJson({
      'items': [
        {'productId': 'p1', 'quantity': 2, 'price': 100.0},
        {'productId': 'p2', 'quantity': 1, 'price': 50.0},
      ],
      'summary': {'subTotal': 250, 'tax': 45, 'totalAmount': 295},
    });

    test('counts products and units separately', () {
      expect(cart.distinctCount, 2); // navbar badge
      expect(cart.itemCount, 3); // "3 items ready for checkout"
    });

    test('withQuantity updates one item and recalculates the summary', () {
      final changed = cart.withQuantity('p1', 3);
      expect(changed.itemOf('p1')!.quantity, 3);
      expect(changed.effectiveSummary.subTotal, closeTo(350, 0.001));
      expect(changed.effectiveSummary.totalAmount, closeTo(413, 0.001));
    });

    test('withQuantity below 1 removes the item', () {
      final changed = cart.withQuantity('p2', 0);
      expect(changed.contains('p2'), isFalse);
      expect(changed.distinctCount, 1);
    });

    test('backend errors become the website messages', () {
      expect(
        cartErrorMessage(ApiException('Insufficient stock for product', statusCode: 400), 'x'),
        'Cannot add more. Maximum available product stock reached.',
      );
      expect(cartErrorMessage(ApiException('Forbidden', statusCode: 403), 'x'),
          'Your session has expired. Please log in again.');
      expect(
        cartErrorMessage(ApiException('java.lang.ClassCastException: cannot be cast to UserPrincipal'), 'x'),
        'Session invalid. Please log in again.',
      );
      expect(cartErrorMessage(ApiException(''), 'Failed to update item quantity'), 'Failed to update item quantity');
      expect(cartErrorMessage(StateError('boom'), 'fallback'), 'fallback');
    });
  });

  group('orders', () {
    final order = Order.fromJson({
      'id': 'o1',
      'orderNumber': 'ORD-1001',
      'totalAmount': 500,
      'finalAmount': 540,
      'orderStatus': 'placed',
      'paymentStatus': 'pending',
      'paymentMethod': 'upi',
      'addressSnapshot': {
        'fullName': 'Test User',
        'phoneNumber': '9876543210',
        'houseNumber': '12',
        'street': 'MG Road',
        'city': 'Pune',
        'state': 'Maharashtra',
        'pincode': '411001',
      },
      'items': [
        {'productId': 'p1', 'productName': 'Shoe', 'price': 250, 'quantity': 2},
      ],
      'createdAt': '2026-12-01T10:00:00Z',
    });

    test('parses the backend order and normalises the enums', () {
      expect(order.displayNumber, 'ORD-1001');
      expect(order.orderStatus, 'PLACED');
      expect(order.statusLabel, 'Placed');
      expect(order.paymentMethodLabel, 'UPI');
      expect(order.itemCount, 2);
      expect(order.payable, 540);
    });

    test('an unpaid online order can be paid again or cancelled', () {
      expect(order.awaitingPayment, isTrue);
      expect(order.canCancel, isTrue);
      expect(order.paymentStatusLabel, 'Payment pending');
    });

    test('COD shows "Pay on delivery" and shipped orders cannot be cancelled', () {
      final cod = Order.fromJson({'id': 'o2', 'orderStatus': 'SHIPPED', 'paymentStatus': 'PENDING', 'paymentMethod': 'COD'});
      expect(cod.paymentStatusLabel, 'Pay on delivery');
      expect(cod.awaitingPayment, isFalse);
      expect(cod.canCancel, isFalse);
      expect(cod.statusRank, greaterThan(OrderLabels.rankOf('PACKED')));
    });

    test('the order address becomes a saved address with the same key', () {
      final saved = SavedAddress.fromOrder(order.address, 'order-o1');
      expect(saved.fullName, 'Test User');
      expect(saved.dedupeKey, '9876543210|411001|12|mg road');
      expect(saved.toOrderSnapshot()['country'], 'India');
    });
  });

  group('reviews', () {
    test('stats match the website maths', () {
      final stats = ReviewStats.of(sampleReviews());
      expect(stats.total, 6);
      expect(stats.counts.values.fold<int>(0, (a, b) => a + b), 6);
      expect(stats.average, inInclusiveRange(1, 5));
      expect(stats.recommendPercent, inInclusiveRange(0, 100));
    });

    test('no reviews gives zeros instead of dividing by zero', () {
      final stats = ReviewStats.of(const []);
      expect(stats.total, 0);
      expect(stats.average, 0);
      expect(stats.recommendPercent, 0);
    });
  });

  group('product filters (website Filters panel)', () {
    final products = [
      ProductSummary.fromJson({'id': 'a', 'name': 'Phone', 'brand': 'Nova ', 'categoryPath': ['Electronics', 'Mobiles']}),
      ProductSummary.fromJson({'id': 'b', 'name': 'Shirt', 'brand': 'aurora wear', 'categoryPath': ['Fashion']}),
      ProductSummary.fromJson({'id': 'c', 'name': 'Case', 'brand': 'nova', 'categoryPath': ['Electronics']}),
      ProductSummary.fromJson({'id': 'd', 'name': 'Mug'}),
    ];
    List<String> ids({String? brand, String? category}) =>
        [for (final p in products) if (matchesFilters(p, brand: brand, category: category)) p.id];

    test('brands are listed once each, A to Z', () {
      expect(brandsOf(products), ['aurora wear', 'Nova']);
    });

    test('brand and category match ignoring case and spaces', () {
      expect(ids(brand: 'NOVA'), ['a', 'c']);
      expect(ids(category: ' mobiles'), ['a']);
      expect(ids(brand: 'nova', category: 'fashion'), isEmpty);
      expect(ids(), ['a', 'b', 'c', 'd']);
    });

    test('an empty filter set means "nothing chosen"', () {
      expect(const ProductFilters().isEmpty, isTrue);
      expect(const ProductFilters(brand: 'Nova').isEmpty, isFalse);
    });
  });

  test('every policy link points to an existing policy', () {
    expect(Policy.all, hasLength(9));
    for (final p in Policy.all) {
      expect(Policy.bySlug(p.slug), same(p));
      for (final section in p.sections) {
        for (final block in section.blocks.where((b) => b.isLink)) {
          expect(Policy.bySlug(block.linkSlug!), isNotNull, reason: '${p.slug} → ${block.linkSlug}');
        }
      }
    }
  });
}
