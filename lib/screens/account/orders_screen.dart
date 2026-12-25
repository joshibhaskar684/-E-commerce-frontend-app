import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../routes.dart';
import 'order_widgets.dart';

enum _StatusTab {
  all('All orders'),
  onTheWay('On the way'),
  delivered('Delivered'),
  cancelled('Cancelled');

  const _StatusTab(this.label);
  final String label;
}

enum _TimeFilter { all, last30Days, last3Months, thisYear }

/// My Orders (website: app/(public)/(account)/account/orders/page.jsx).
/// GET /order/user · POST /order/{id}/cancel
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _search = TextEditingController();
  String _query = '';
  _StatusTab _tab = _StatusTab.all;
  _TimeFilter _time = _TimeFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OrdersProvider>().fetch();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _timeLabel(_TimeFilter f) => switch (f) {
        _TimeFilter.all => 'All time',
        _TimeFilter.last30Days => 'Last 30 days',
        _TimeFilter.last3Months => 'Past 3 months',
        _TimeFilter.thisYear => '${DateTime.now().year}',
      };

  /// Same filters as the website: status tab, search, time.
  List<Order> _filter(List<Order> all) {
    final q = _query.trim().toLowerCase();
    final now = DateTime.now();
    return all.where((o) {
      switch (_tab) {
        case _StatusTab.all:
          break;
        case _StatusTab.delivered:
          if (!o.isDelivered) return false;
        case _StatusTab.cancelled:
          if (!o.isCancelled) return false;
        case _StatusTab.onTheWay:
          if (o.isDelivered || o.isCancelled || o.awaitingPayment) return false;
      }
      if (q.isNotEmpty) {
        final matchesId = o.displayNumber.toLowerCase().contains(q) || o.id.toLowerCase().contains(q);
        final matchesProduct = o.items.any((i) => i.name.toLowerCase().contains(q));
        if (!matchesId && !matchesProduct) return false;
      }
      final created = o.createdAt;
      if (_time != _TimeFilter.all && created != null) {
        final days = now.difference(created).inMinutes / (60 * 24);
        if (_time == _TimeFilter.last30Days && days > 30) return false;
        if (_time == _TimeFilter.last3Months && days > 90) return false;
        if (_time == _TimeFilter.thisYear && created.year != now.year) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (!context.select<AuthProvider, bool>((a) => a.isLoggedIn)) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Orders')),
        body: EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Login to see your orders',
          message: 'Your orders are saved to your Quick account.',
          actionLabel: 'Login / Sign up',
          onAction: () async {
            if (await AppRoutes.ensureLoggedIn(context) && context.mounted) {
              context.read<OrdersProvider>().fetch();
            }
          },
        ),
      );
    }
    final provider = context.watch<OrdersProvider>();
    final orders = provider.orders;
    final filtered = _filter(orders);
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget content;
    if (!provider.loaded && (provider.loading || provider.error == null)) {
      content = Column(children: List.generate(3, (_) => const _OrderCardSkeleton()));
    } else if (provider.error != null && orders.isEmpty) {
      content = _Message(
        icon: Icons.error_outline_rounded,
        iconTone: Tone.red,
        title: "Couldn't load your orders",
        message: provider.error!.message,
        actionLabel: 'Try again',
        onAction: provider.fetch,
      );
    } else if (filtered.isEmpty) {
      content = _Message(
        icon: Icons.inventory_2_outlined,
        title: 'No orders found',
        message: _query.trim().isNotEmpty
            ? 'No results matching "${_query.trim()}". Try another keyword.'
            : "You don't have any orders under this category yet.",
        actionLabel: _query.trim().isNotEmpty ? 'Clear search' : 'Start shopping',
        onAction: _query.trim().isNotEmpty
            ? () {
                _search.clear();
                setState(() => _query = '');
              }
            : () => AppRoutes.openAllProducts(context),
      );
    } else {
      content = Column(
        children: [
          for (final o in filtered)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: _OrderCard(order: o)),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My Orders')),
      body: RefreshIndicator(
        onRefresh: provider.fetch,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${orders.length} ${orders.length == 1 ? 'order' : 'orders'} placed',
                          style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                      TextButton(
                        onPressed: () => AppRoutes.openAllProducts(context),
                        child: const Text('Explore products'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search by product name or order ID...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final tab in _StatusTab.values) ...[
                    ChoiceChip(
                      label: Text(tab.label),
                      selected: _tab == tab,
                      showCheckmark: false,
                      selectedColor: const Color(0xFFFACC15),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _tab == tab ? Colors.black : null,
                      ),
                      onSelected: (_) => setState(() => _tab = tab),
                    ),
                    const SizedBox(width: 8),
                  ],
                  PopupMenuButton<_TimeFilter>(
                    tooltip: 'Filter orders by time',
                    initialValue: _time,
                    onSelected: (v) => setState(() => _time = v),
                    itemBuilder: (_) => [
                      for (final f in _TimeFilter.values) PopupMenuItem(value: f, child: Text(_timeLabel(f))),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [Text(_timeLabel(_time)), const Icon(Icons.arrow_drop_down_rounded, size: 20)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: content),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5);
    final address = order.address;
    final deliveringTo = [address.streetLine, address.city].where((s) => s.isNotEmpty).join(', ');

    Widget meta(String label, String value, {bool bold = false}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style: TextStyle(fontSize: 10.5, letterSpacing: 0.5, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ],
        );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top bar: order metadata
          Container(
            color: scheme.surfaceContainerLow,
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 22,
                  runSpacing: 8,
                  children: [
                    meta('Order placed', order.createdAt == null ? '—' : formatOrderDate(order.createdAt)),
                    meta('Total', formatPrice(order.payable), bold: true),
                    meta('Ship to', address.fullName.isEmpty ? '—' : address.fullName),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '#${order.displayNumber}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.4),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => showInvoiceSheet(context, order),
                      icon: const Icon(Icons.description_outlined, size: 16),
                      label: const Text('Invoice'),
                    ),
                    TextButton(
                      onPressed: () => AppRoutes.openOrder(context, order.id),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [Text('Details'), Icon(Icons.chevron_right_rounded, size: 18)],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),
          // Status
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OrderStatusBadge(order: order),
                Text(orderStatusNote(order), style: small),
              ],
            ),
          ),
          // Items
          for (final (i, item) in order.items.indexed) ...[
            if (i > 0) const Divider(indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OrderItemTile(item: item),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SmallButton(icon: Icons.replay_rounded, label: 'Buy again', onTap: () => buyAgain(context, item)),
                      if (order.isDelivered)
                        _SmallButton(
                          icon: Icons.star_rounded,
                          iconColor: starColor,
                          label: 'Rate & review',
                          onTap: () => showRateItemSheet(context, item),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          // Footer: address, payment and actions
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.place_outlined, size: 15, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: small,
                          children: [
                            const TextSpan(text: 'Delivering to '),
                            TextSpan(
                              text: deliveringTo.isEmpty ? '—' : deliveringTo,
                              style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.credit_card_rounded, size: 15, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: small,
                          children: [
                            TextSpan(text: '${order.paymentMethodLabel} · '),
                            TextSpan(
                              text: order.paymentStatusLabel,
                              style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if ((!order.isCancelled && !order.awaitingPayment) || order.canCancel) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!order.isCancelled && !order.awaitingPayment)
                        _SmallButton(
                          icon: Icons.local_shipping_outlined,
                          label: 'Track package',
                          onTap: () => showTrackingSheet(context, order),
                        ),
                      if (order.canCancel)
                        _SmallButton(
                          icon: Icons.cancel_outlined,
                          label: 'Cancel order',
                          danger: true,
                          onTap: () => showCancelOrderSheet(context, order),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.icon, required this.label, required this.onTap, this.iconColor, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger ? scheme.error : null;
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        foregroundColor: color,
        side: BorderSide(color: danger ? scheme.error.withValues(alpha: 0.5) : scheme.outlineVariant),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 16, color: iconColor ?? color),
      label: Text(label),
    );
  }
}

/// Error / empty block inside the list (keeps pull-to-refresh working).
class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.iconTone = Tone.grey,
  });

  final IconData icon;
  final Tone iconTone;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(color: iconTone.background(context), shape: BoxShape.circle),
              child: Icon(icon,
                  size: 40,
                  color: iconTone == Tone.grey ? scheme.onSurfaceVariant : iconTone.foreground(context)),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

class _OrderCardSkeleton extends StatelessWidget {
  const _OrderCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 14),
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 160, height: 16, radius: 6),
              SizedBox(height: 14),
              ListTileSkeleton(),
            ],
          ),
        ),
      ),
    );
  }
}
