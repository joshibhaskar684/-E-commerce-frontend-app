import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/order.dart';
import '../../widgets/shop_widgets.dart';
import '../account/order_details_screen.dart';
import '../products/product_list_screen.dart';

/// "Order placed!" / "Payment successful!" (website: checkout success view).
class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final cod = order.isCod;
    final a = order.address;
    final delivery = DateFormat('EEE, d MMM').format(
      (order.createdAt ?? DateTime.now()).add(const Duration(days: OrderLabels.estimatedDeliveryDays)),
    );

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Order confirmed')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: const BoxDecoration(color: AppColors.brandYellow, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 38, color: Colors.black),
                  ),
                  const SizedBox(height: 16),
                  Text(cod ? 'Order placed!' : 'Payment successful!',
                      style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    cod
                        ? 'Thank you for shopping with us. Please keep the amount ready at delivery.'
                        : 'Thank you for shopping with us. Your payment was received and your order is confirmed.',
                    textAlign: TextAlign.center,
                    style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InfoRow(label: 'Order ID', value: '#${order.displayNumber}'),
                        const Divider(),
                        InfoRow(label: 'Order status', value: order.statusLabel),
                        InfoRow(
                          label: 'Estimated delivery',
                          value: delivery,
                          valueColor: Tone.green.foreground(context),
                        ),
                        InfoRow(label: 'Payment method', value: order.paymentMethodLabel),
                        InfoRow(label: cod ? 'Pay on delivery' : 'Total paid', value: formatPrice(order.payable), bold: true),
                        const Divider(),
                        const SizedBox(height: 6),
                        Text('Delivering to', style: TextStyle(color: scheme.onSurfaceVariant)),
                        const SizedBox(height: 2),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: a.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (a.phoneNumber.isNotEmpty) TextSpan(text: ' (${a.phoneNumber})'),
                          ]),
                        ),
                        Text(a.oneLine, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => OrderDetailsScreen(orderId: order.id)),
                      ),
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('View order details'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        final nav = Navigator.of(context);
                        nav.popUntil((r) => r.isFirst);
                        nav.push(MaterialPageRoute(builder: (_) => const ProductListScreen.all()));
                      },
                      child: const Text('Continue shopping'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
