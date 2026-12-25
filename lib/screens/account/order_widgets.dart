import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/formatters.dart';
import '../../models/order.dart';
import '../../providers/cart_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/net_image.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/state_views.dart';
import '../routes.dart';

/// Pieces shared by the orders list and the order details screen
/// (website: account/orders/page.jsx and account/orders/[orderId]/page.jsx).

/// Status pill. [list] = the orders-list wording ("Arriving by …",
/// "Delivered on …"); otherwise the details-page wording (status label).
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.order, this.list = true});

  final Order order;
  final bool list;

  @override
  Widget build(BuildContext context) {
    if (order.isDelivered) {
      final when = order.deliveredDate;
      return TonePill(
        tone: Tone.green,
        icon: Icons.check_circle_outline_rounded,
        label: list ? 'Delivered${when != null ? ' on $when' : ''}' : order.statusLabel,
      );
    }
    if (order.isCancelled) {
      return TonePill(tone: Tone.red, icon: Icons.cancel_outlined, label: list ? 'Cancelled' : order.statusLabel);
    }
    if (order.awaitingPayment) {
      return TonePill(tone: Tone.yellow, icon: Icons.schedule_rounded, label: order.paymentStatusLabel);
    }
    return TonePill(
      tone: Tone.grey,
      icon: Icons.local_shipping_outlined,
      label: list ? 'Arriving by ${order.expectedDelivery ?? 'soon'}' : order.statusLabel,
    );
  }
}

/// Grey note next to the badge on the orders list.
String orderStatusNote(Order order) {
  if (order.isDelivered) return 'Your item has been delivered';
  if (order.isCancelled) return 'This order was cancelled';
  if (order.awaitingPayment) return 'Payment was not completed for this order';
  return 'Order ${order.statusLabel == '—' ? 'placed' : order.statusLabel.toLowerCase()}';
}

/// Product image + name + price line of one order item.
class OrderItemTile extends StatelessWidget {
  const OrderItemTile({super.key, required this.item, this.alwaysShowUnitPrice = false});

  final OrderItem item;

  /// Details page always shows "₹price × qty"; the list only when qty > 1.
  final bool alwaysShowUnitPrice;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    void open() {
      if (item.productId.isNotEmpty) AppRoutes.openProduct(context, item.productId);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: open,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 68,
              height: 68,
              color: Colors.white,
              padding: const EdgeInsets.all(5),
              child: NetImage(item.productImage, fit: BoxFit.contain),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: open,
                child: Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: formatPrice(item.lineTotal), style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (alwaysShowUnitPrice || item.quantity > 1)
                      TextSpan(
                        text: alwaysShowUnitPrice
                            ? '   ${formatPrice(item.price)} × ${item.quantity}'
                            : '   (${formatPrice(item.price)} × ${item.quantity})',
                        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Buy again": adds one unit back to the cart (website handleBuyAgain).
Future<void> buyAgain(BuildContext context, OrderItem item) async {
  if (!await AppRoutes.ensureLoggedIn(context, reason: 'Please login first to add items to cart')) return;
  if (!context.mounted) return;
  try {
    await context.read<CartProvider>().addProduct(
          productId: item.productId,
          name: item.name,
          image: item.productImage,
          price: item.price,
        );
    if (context.mounted) {
      showAppSnack(
        context,
        '${item.name} added to cart successfully!',
        actionLabel: 'VIEW CART',
        onAction: () => AppRoutes.goToCart(context),
      );
    }
  } on ApiException catch (e) {
    if (context.mounted) showAppSnack(context, e.message);
  }
}

// ── Track package ─────────────────────────────────────────────────────────

const _trackingSteps = [
  ('CONFIRMED', 'Order Confirmed', 'Order verified and sent to the seller'),
  ('PACKED', 'Packed', 'Your items are packed and ready to ship'),
  ('SHIPPED', 'Shipped', 'Handed over to our delivery partner'),
  ('OUT_FOR_DELIVERY', 'Out for Delivery', 'Courier partner is on the way to your address'),
  ('DELIVERED', 'Delivered', 'Package delivered'),
];

Future<void> showTrackingSheet(BuildContext context, Order order) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final t = Theme.of(context).textTheme;
      final scheme = Theme.of(context).colorScheme;
      final current = order.statusRank;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_shipping_outlined),
                  const SizedBox(width: 8),
                  Text('Tracking information', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 2),
              Text('Order #${order.displayNumber}', style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 20),
              for (final (i, (status, title, desc)) in _trackingSteps.indexed)
                Builder(builder: (context) {
                  final rank = OrderLabels.rankOf(status);
                  final done = current >= rank;
                  final isNext = !done && (i == 0 || current >= OrderLabels.rankOf(_trackingSteps[i - 1].$1));
                  final reached = order.reachedAt(status);
                  final subtitle = done && reached != null
                      ? '$desc · ${formatOrderDate(reached)}'
                      : done
                          ? desc
                          : status == 'DELIVERED'
                              ? 'Expected by ${order.expectedDelivery ?? 'soon'}'
                              : 'Pending';
                  return TimelineStep(
                    index: i,
                    title: title,
                    subtitle: subtitle,
                    done: done,
                    isNext: isNext,
                    isLast: i == _trackingSteps.length - 1,
                  );
                }),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// One step of a vertical timeline: ✓ when done, yellow dot when it is the
/// next step, a number otherwise.
class TimelineStep extends StatelessWidget {
  const TimelineStep({
    super.key,
    required this.index,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.isNext,
    required this.isLast,
  });

  final int index;
  final String title;
  final String subtitle;
  final bool done;
  final bool isNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final active = done || isNext;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? scheme.onSurface
                        : isNext
                            ? const Color(0xFFFACC15)
                            : scheme.surfaceContainerHigh,
                  ),
                  child: done
                      ? Icon(Icons.check_rounded, size: 16, color: scheme.surface)
                      : isNext
                          ? Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
                            )
                          : Text('${index + 1}',
                              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: done ? scheme.onSurface : scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 8 : 22, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: active ? null : scheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Cancel order ──────────────────────────────────────────────────────────

const cancelReasons = [
  'Ordered by mistake',
  'Found cheaper alternative elsewhere',
  'Delivery time is too long',
  'Need to change shipping address',
  'Other reason',
];

/// Asks for a reason and cancels the order. Returns true when cancelled.
Future<bool> showCancelOrderSheet(BuildContext context, Order order) async {
  final cancelled = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CancelOrderSheet(order: order),
  );
  if (cancelled == true && context.mounted) {
    showAppSnack(context, 'Order #${order.displayNumber} cancelled successfully');
  }
  return cancelled == true;
}

class _CancelOrderSheet extends StatefulWidget {
  const _CancelOrderSheet({required this.order});
  final Order order;

  @override
  State<_CancelOrderSheet> createState() => _CancelOrderSheetState();
}

class _CancelOrderSheetState extends State<_CancelOrderSheet> {
  String _reason = cancelReasons.first;

  Future<void> _confirm() async {
    final orders = context.read<OrdersProvider>();
    try {
      await orders.cancel(widget.order.id, remarks: _reason);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final busy = context.select<OrdersProvider, bool>((o) => o.isCancelling(widget.order.id));
    final order = widget.order;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: scheme.error),
                  const SizedBox(width: 8),
                  Text('Cancel this order?',
                      style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.error)),
                ],
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: TextStyle(color: scheme.onSurfaceVariant),
                  children: [
                    const TextSpan(text: 'Order '),
                    TextSpan(
                      text: '#${order.displayNumber}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSurface),
                    ),
                    const TextSpan(text: ' will be cancelled.'),
                    if (order.isPaid)
                      const TextSpan(
                        text: ' This order was paid online; our team will process the refund to your original '
                            'payment method.',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text('Reason for cancellation',
                  style: t.labelMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _reason,
                isExpanded: true,
                items: [for (final r in cancelReasons) DropdownMenuItem(value: r, child: Text(r))],
                onChanged: busy ? null : (v) => setState(() => _reason = v ?? _reason),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy ? null : () => Navigator.pop(context, false),
                      child: const Text('Keep order'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: Colors.white),
                      onPressed: busy ? null : _confirm,
                      child: Text(busy ? 'Cancelling...' : 'Confirm cancellation', textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Invoice ───────────────────────────────────────────────────────────────

String _invoiceDate(Order o) => o.createdAt == null ? '—' : DateFormat('d/M/yyyy').format(o.createdAt!);

/// Plain-text invoice for the clipboard (the website prints the page instead).
String invoiceText(Order o) {
  final a = o.address;
  final b = StringBuffer()
    ..writeln('TAX INVOICE')
    ..writeln('Quick E-Commerce Retail Pvt. Ltd.')
    ..writeln('GSTIN: 07AAACQ9821L1ZV')
    ..writeln('Order #${o.displayNumber} · Date: ${_invoiceDate(o)}')
    ..writeln()
    ..writeln('Delivered to: ${a.fullName}')
    ..writeln(a.streetLine)
    ..writeln('${a.city}, ${a.state} - ${a.pincode}')
    ..writeln('Phone: ${a.phoneNumber}')
    ..writeln()
    ..writeln('Payment: ${o.paymentMethodLabel} · ${o.paymentStatusLabel}')
    ..writeln();
  for (final i in o.items) {
    b.writeln('${i.name}  ×${i.quantity}  ${formatPrice(i.price)}  =  ${formatPrice(i.lineTotal)}');
  }
  b
    ..writeln()
    ..writeln('Subtotal: ${formatPrice(o.subTotal)}');
  if (o.discount > 0) b.writeln('Discount: -${formatPrice(o.discount)}');
  b.writeln('Shipping: ${o.deliveryFee > 0 ? formatPrice(o.deliveryFee) : 'FREE'}');
  if (o.tax > 0) b.writeln('Tax (GST): ${formatPrice(o.tax)}');
  b.writeln('Grand total: ${formatPrice(o.payable)}');
  return b.toString();
}

Future<void> showInvoiceSheet(BuildContext context, Order order) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, controller) => _InvoiceView(order: order, controller: controller),
    ),
  );
}

class _InvoiceView extends StatelessWidget {
  const _InvoiceView({required this.order, required this.controller});

  final Order order;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final a = order.address;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12);
    final head = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );

    Widget cell(String text, {TextAlign align = TextAlign.start, bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(text,
              textAlign: align, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w600 : null)),
        );

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TAX INVOICE', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Quick E-Commerce Retail Pvt. Ltd.', style: muted),
                  Text('GSTIN: 07AAACQ9821L1ZV', style: muted.copyWith(fontSize: 11)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('#${order.displayNumber}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 2),
                Text('Date: ${_invoiceDate(order)}', style: muted),
              ],
            ),
          ],
        ),
        const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DELIVERED TO', style: head),
                  const SizedBox(height: 4),
                  Text(a.fullName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                  if (a.streetLine.isNotEmpty) Text(a.streetLine, style: muted),
                  Text('${a.city}, ${a.state} - ${a.pincode}', style: muted),
                  Text('Phone: ${a.phoneNumber}', style: muted),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('PAYMENT', style: head),
                const SizedBox(height: 4),
                Text(order.paymentMethodLabel, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(
                  order.paymentStatusLabel,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: (order.isPaid ? Tone.green : Tone.yellow).foreground(context),
                  ),
                ),
              ],
            ),
          ],
        ),
        const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
        Table(
          columnWidths: const {0: FlexColumnWidth(3), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1.6), 3: FlexColumnWidth(1.6)},
          border: TableBorder(horizontalInside: BorderSide(color: scheme.outlineVariant)),
          children: [
            TableRow(children: [
              Text('Item', style: head),
              Text('Qty', style: head, textAlign: TextAlign.center),
              Text('Price', style: head, textAlign: TextAlign.end),
              Text('Total', style: head, textAlign: TextAlign.end),
            ]),
            for (final i in order.items)
              TableRow(children: [
                cell(i.name, bold: true),
                cell('${i.quantity}', align: TextAlign.center),
                cell(formatPrice(i.price), align: TextAlign.end),
                cell(formatPrice(i.lineTotal), align: TextAlign.end, bold: true),
              ]),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              InfoRow(label: 'Subtotal', value: formatPrice(order.subTotal)),
              if (order.discount > 0)
                InfoRow(
                  label: 'Discount',
                  value: '-${formatPrice(order.discount)}',
                  valueColor: Tone.green.foreground(context),
                ),
              InfoRow(
                label: 'Shipping',
                value: order.deliveryFee > 0 ? formatPrice(order.deliveryFee) : 'FREE',
                valueColor: order.deliveryFee > 0 ? null : Tone.green.foreground(context),
              ),
              if (order.tax > 0) InfoRow(label: 'Tax (GST)', value: formatPrice(order.tax)),
              const Divider(),
              InfoRow(label: 'Grand total', value: formatPrice(order.payable), bold: true),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: invoiceText(order)));
                  if (context.mounted) showAppSnack(context, 'Invoice copied');
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy invoice'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Rate & review (orders list) ───────────────────────────────────────────

/// Same as the website: thanks the user (there is no reviews API yet).
Future<void> showRateItemSheet(BuildContext context, OrderItem item) async {
  final submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _RateItemSheet(item: item),
  );
  if (submitted == true && context.mounted) {
    showAppSnack(context, 'Thank you for rating this product! Your review has been submitted.');
  }
}

class _RateItemSheet extends StatefulWidget {
  const _RateItemSheet({required this.item});
  final OrderItem item;

  @override
  State<_RateItemSheet> createState() => _RateItemSheetState();
}

class _RateItemSheetState extends State<_RateItemSheet> {
  int _rating = 5;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final label = t.labelMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Rate & review', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text(widget.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 18),
              Text('Overall rating', style: label),
              const SizedBox(height: 6),
              StarPicker(value: _rating, onChanged: (v) => setState(() => _rating = v)),
              const SizedBox(height: 16),
              Text('Your feedback (optional)', style: label),
              const SizedBox(height: 6),
              TextField(
                controller: _comment,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(hintText: 'Share details of your experience with this item...'),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit review')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
