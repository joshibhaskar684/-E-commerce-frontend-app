import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../models/cart.dart';
import '../../widgets/shop_widgets.dart';

/// "Order summary" card. The website shows the same rows on the cart,
/// checkout and order-details pages:
/// Price (n items) · Discount · Delivery · Taxes & GST · Total.
class PriceDetailsCard extends StatelessWidget {
  const PriceDetailsCard({
    super.key,
    required this.itemCount,
    required this.subTotal,
    required this.total,
    this.discount = 0,
    this.deliveryFee = 0,
    this.tax = 0,
    this.title = 'Order summary',
    this.totalLabel = 'Total',
    this.showSavings = true,
    this.children = const [],
  });

  /// Cart summary from the backend (or the local fallback, see
  /// [Cart.effectiveSummary]).
  factory PriceDetailsCard.fromCart(CartSummary s, {required int itemCount, List<Widget> children = const []}) =>
      PriceDetailsCard(
        itemCount: itemCount,
        subTotal: s.subTotal ?? 0,
        discount: s.discount ?? 0,
        deliveryFee: s.deliveryFee ?? 0,
        tax: s.tax ?? 0,
        total: s.totalAmount ?? 0,
        children: children,
      );

  final int itemCount;
  final double subTotal;
  final double discount;
  final double deliveryFee;
  final double tax;
  final double total;
  final String title;
  final String totalLabel;

  /// Green "You will save ₹X on this order!" note when there is a discount.
  final bool showSavings;

  /// Extra content under the totals (buttons, coupon box …).
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final green = Tone.green.foreground(context);

    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            InfoRow(label: 'Price ($itemCount ${itemCount == 1 ? 'item' : 'items'})', value: formatPrice(subTotal)),
            InfoRow(
              label: 'Discount',
              value: discount > 0 ? '-${formatPrice(discount)}' : '₹0',
              valueColor: discount > 0 ? green : scheme.onSurfaceVariant,
            ),
            InfoRow(
              label: 'Delivery',
              value: deliveryFee > 0 ? formatPrice(deliveryFee) : 'FREE',
              valueColor: deliveryFee > 0 ? null : green,
            ),
            if (tax > 0) InfoRow(label: 'Taxes & GST', value: formatPrice(tax)),
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(totalLabel, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
                Text(formatPrice(total), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
            if (showSavings && discount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Tone.green.background(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'You will save ${formatPrice(discount)} on this order!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
              ),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}
