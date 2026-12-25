import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../models/order.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../cart/price_details_card.dart';
import '../routes.dart';
import 'order_widgets.dart';

/// One order (website: app/(public)/(account)/account/orders/[orderId]/page.jsx).
/// GET /order/{id} · POST /order/{id}/cancel
class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  bool _loading = true;
  ApiException? _error;
  int _rating = 0;
  bool _hasRated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<OrdersProvider>().fetchOne(widget.orderId);
    } on ApiException catch (e) {
      _error = e;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel(Order order) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Cancel order #${order.displayNumber}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep order')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel order')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<OrdersProvider>().cancel(order.id, remarks: 'Cancelled by customer');
      if (mounted) showAppSnack(context, 'Order #${order.displayNumber} cancelled successfully');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    }
  }

  void _submitRating() {
    if (_rating == 0) {
      showAppSnack(context, 'Please select a star rating first');
      return;
    }
    setState(() => _hasRated = true);
    showAppSnack(context, 'Thank you for rating this product!');
  }

  @override
  Widget build(BuildContext context) {
    final order = context.select<OrdersProvider, Order?>((p) => p.byId(widget.orderId));

    if (order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order details')),
        body: _loading
            ? const _DetailsSkeleton()
            : _NotAvailable(message: _error?.message ?? 'We could not find this order.', onRetry: _load),
      );
    }

    final cancelling = context.select<OrdersProvider, bool>((p) => p.isCancelling(order.id));
    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${order.displayNumber}', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Invoice',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => showInvoiceSheet(context, order),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            const PromoStrip(
              icon: Icons.inventory_2_outlined,
              text: 'Track, cancel or reorder your purchases · Easy 7-day returns',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(order: order),
                  const SizedBox(height: 16),
                  if (order.isCancelled) _CancelledNotice(order: order) else _DeliveryProgress(order: order),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Items in this order (${order.items.length})',
                    icon: Icons.inventory_2_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, item) in order.items.indexed) ...[
                          if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
                          OrderItemTile(item: item, alwaysShowUnitPrice: true),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: () => buyAgain(context, item),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              icon: const Icon(Icons.replay_rounded, size: 16),
                              label: const Text('Buy again'),
                            ),
                          ),
                        ],
                        if (order.canCancel) ...[
                          const Padding(padding: EdgeInsets.only(top: 12, bottom: 4), child: Divider()),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                              onPressed: cancelling ? null : () => _cancel(order),
                              icon: const Icon(Icons.cancel_outlined, size: 18),
                              label: Text(cancelling ? 'Cancelling...' : 'Cancel order'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (order.isDelivered) ...[
                    const SizedBox(height: 14),
                    _RateExperience(
                      rating: _rating,
                      hasRated: _hasRated,
                      onChanged: (v) => setState(() => _rating = v),
                      onSubmit: _submitRating,
                    ),
                  ],
                  const SizedBox(height: 14),
                  PriceDetailsCard(
                    itemCount: order.itemCount,
                    subTotal: order.subTotal,
                    discount: order.discount,
                    deliveryFee: order.deliveryFee,
                    tax: order.tax,
                    total: order.payable,
                    totalLabel: order.isPaid ? 'Total paid' : 'Order total',
                    showSavings: false,
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Delivery address',
                    icon: Icons.place_outlined,
                    child: _AddressBlock(address: order.address),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Payment',
                    icon: Icons.credit_card_rounded,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(order.paymentMethodLabel, style: const TextStyle(fontWeight: FontWeight.w500)),
                        ),
                        TonePill(
                          label: order.paymentStatusLabel,
                          tone: order.isPaid
                              ? Tone.green
                              : order.awaitingPayment
                                  ? Tone.yellow
                                  : Tone.grey,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _NeedHelp(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Order #${order.displayNumber}', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OrderStatusBadge(order: order, list: false),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_rounded, size: 15, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(
                  'Placed on ${order.createdAt == null ? '—' : formatOrderDate(order.createdAt)}',
                  style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _CancelledNotice extends StatelessWidget {
  const _CancelledNotice({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final red = Tone.red.foreground(context);
    final entry = order.cancelEntry;
    final when = entry?.changedAt == null ? 'Cancelled' : 'Cancelled on ${formatOrderDate(entry!.changedAt)}';
    final remarks = (entry?.remarks ?? '').trim();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Tone.red.background(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: red.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cancel_outlined, color: red, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('This order was cancelled', style: TextStyle(color: red, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(remarks.isEmpty ? when : '$when · $remarks',
                    style: TextStyle(color: red.withValues(alpha: 0.85), fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryProgress extends StatelessWidget {
  const _DeliveryProgress({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final rank = order.statusRank;
    final steps = [
      ('Ordered', order.awaitingPayment ? order.paymentStatusLabel : 'Order placed', true),
      ('Confirmed', 'Verified by seller', rank >= OrderLabels.rankOf('CONFIRMED')),
      ('Shipped', 'Handed to courier', rank >= OrderLabels.rankOf('SHIPPED')),
      ('Out for Delivery', 'Assigned to courier', rank >= OrderLabels.rankOf('OUT_FOR_DELIVERY')),
      (
        'Delivered',
        order.isDelivered
            ? 'Delivered${order.deliveredDate != null ? ' on ${order.deliveredDate}' : ''}'
            : 'Expected by ${order.expectedDelivery ?? 'soon'}',
        order.isDelivered,
      ),
    ];
    return SectionCard(
      title: 'Delivery progress',
      icon: Icons.local_shipping_outlined,
      child: Column(
        children: [
          for (final (i, (title, desc, done)) in steps.indexed)
            TimelineStep(
              index: i,
              title: title,
              subtitle: desc,
              done: done,
              isNext: !done && (i == 0 || steps[i - 1].$3),
              isLast: i == steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _RateExperience extends StatelessWidget {
  const _RateExperience({required this.rating, required this.hasRated, required this.onChanged, required this.onSubmit});

  final int rating;
  final bool hasRated;
  final ValueChanged<int> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final green = Tone.green.foreground(context);
    return SectionCard(
      title: 'Rate your experience',
      icon: Icons.star_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How satisfied are you with the quality and delivery of this order?',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
          const SizedBox(height: 12),
          if (hasRated)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Tone.green.background(context), borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: green, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Thank you! Your feedback has been registered.',
                        style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 12.5)),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StarPicker(value: rating, onChanged: onChanged, size: 30),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: onSubmit,
                  child: const Text('Submit rating'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AddressBlock extends StatelessWidget {
  const _AddressBlock({required this.address});
  final OrderAddress address;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5, height: 1.4);
    final line = [address.streetLine, address.city, address.state].where((s) => s.isNotEmpty).join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(address.fullName.isEmpty ? '—' : address.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(address.pincode.isEmpty ? line : '$line - ${address.pincode}', style: small),
        const SizedBox(height: 4),
        Text.rich(TextSpan(style: small, children: [
          const TextSpan(text: 'Phone: '),
          TextSpan(
            text: address.phoneNumber.isEmpty ? '—' : address.phoneNumber,
            style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w500),
          ),
        ])),
      ],
    );
  }
}

class _NeedHelp extends StatelessWidget {
  const _NeedHelp();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: Tone.yellow.background(context),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.help_outline_rounded, size: 18),
                SizedBox(width: 8),
                Text('Need help with this order?', style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            Text('Contact our customer support for return, replacement, or invoice queries.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
            const SizedBox(height: 4),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => AppRoutes.openPolicy(context, 'returns'),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [Text('Returns & refund policy'), Icon(Icons.chevron_right_rounded, size: 18)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotAvailable extends StatelessWidget {
  const _NotAvailable({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: Tone.red.background(context), shape: BoxShape.circle),
              child: Icon(Icons.error_outline_rounded, size: 48, color: Tone.red.foreground(context)),
            ),
            const SizedBox(height: 20),
            Text('Order not available', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('My orders')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsSkeleton extends StatelessWidget {
  const _DetailsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        ShimmerBox(width: 220, height: 26, radius: 8),
        SizedBox(height: 12),
        ShimmerBox(width: 160, height: 18, radius: 8),
        SizedBox(height: 20),
        ShimmerBox(height: 220, radius: 16),
        SizedBox(height: 14),
        ShimmerBox(height: 160, radius: 16),
        SizedBox(height: 14),
        ShimmerBox(height: 180, radius: 16),
      ],
    );
  }
}
