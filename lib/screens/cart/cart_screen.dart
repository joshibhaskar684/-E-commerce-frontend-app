import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/cart.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/shell_controller.dart';
import '../../widgets/net_image.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../routes.dart';
import 'price_details_card.dart';

/// Shopping cart (website: app/(public)/(account)/account/cart/page.jsx).
/// GET /cart · PUT /cart/item · DELETE /cart/item/{id} · DELETE /cart/clear
///
/// Like the website, + and − change the number at once and save it after a
/// short pause; "+" stops at the product's available stock.
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  StreamSubscription<String>? _messages;
  bool _checkingOut = false;

  @override
  void initState() {
    super.initState();
    // Failed delayed saves (e.g. "Cannot add more…") come back as messages.
    _messages = context.read<CartProvider>().messages.listen((m) {
      if (mounted) showAppSnack(context, m);
    });
  }

  @override
  void dispose() {
    _messages?.cancel();
    super.dispose();
  }

  Future<void> _checkout() async {
    final cart = context.read<CartProvider>();
    if (!context.read<AuthProvider>().isLoggedIn) {
      showAppSnack(context, 'Please log in first to proceed to checkout');
      return;
    }
    if ((cart.cart?.items ?? const []).isEmpty) {
      showAppSnack(context, 'Your cart is empty');
      return;
    }
    setState(() => _checkingOut = true);
    try {
      await cart.flushPending();
      if (mounted) await AppRoutes.openCheckout(context);
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear cart?'),
        content: const Text('Are you sure you want to clear your cart?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear cart')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<CartProvider>().clear();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.select<AuthProvider, bool>((a) => a.isLoggedIn);
    final onCartTab = context.select<ShellController, bool>((s) => s.tab == ShellTab.cart);
    final cart = context.watch<CartProvider>();
    final items = cart.cart?.items ?? const <CartItem>[];
    final hasItems = loggedIn && items.isNotEmpty;

    // Stock is only looked up while the cart is on screen (website does the
    // same when the cart page opens). Each product is asked once.
    if (hasItems && onCartTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<CartProvider>().loadStock();
      });
    }

    return Scaffold(
      appBar: AppBar(title: Text(hasItems ? 'My Cart (${cart.unitCount})' : 'My Cart')),
      body: _body(context, loggedIn, cart, items),
      bottomNavigationBar: hasItems
          ? _CheckoutBar(total: cart.cart!.effectiveSummary.totalAmount ?? 0, busy: _checkingOut, onCheckout: _checkout)
          : null,
    );
  }

  Widget _body(BuildContext context, bool loggedIn, CartProvider cart, List<CartItem> items) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (!loggedIn) {
      return EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Login to see your cart',
        message: 'Items you add to your cart are saved to your Quick account.',
        actionLabel: 'Login / Sign up',
        onAction: () => AppRoutes.ensureLoggedIn(context),
      );
    }
    if (cart.loading && cart.cart == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: List.generate(4, (_) => const ListTileSkeleton()),
      );
    }
    if (cart.cart == null && cart.error != null) {
      return ErrorView(error: cart.error!, onRetry: cart.fetch);
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: cart.fetch,
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: c.maxHeight,
              child: EmptyState(
                icon: Icons.shopping_bag_outlined,
                title: 'Your cart is empty',
                message: 'Looks like you haven\'t added anything yet. Explore products and find something you love.',
                actionLabel: 'Start shopping',
                onAction: () => AppRoutes.openAllProducts(context),
              ),
            ),
          ),
        ),
      );
    }

    final units = cart.unitCount;
    final clearing = cart.isBusy('*');
    return RefreshIndicator(
      onRefresh: cart.fetch,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const PromoStrip(icon: Icons.local_shipping_outlined, text: 'Free delivery on every order · Easy 7-day returns'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('$units ${units == 1 ? 'item' : 'items'} ready for checkout',
                    style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                      onPressed: () => AppRoutes.openAllProducts(context),
                      child: const Text('Continue shopping'),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: scheme.error, minimumSize: const Size(0, 38)),
                      onPressed: clearing ? null : _confirmClear,
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: Text(clearing ? 'Clearing...' : 'Clear cart'),
                    ),
                  ],
                ),
                if (cart.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(cart.error!, style: TextStyle(color: scheme.error)),
                  ),
                const SizedBox(height: 12),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _CartItemCard(
                      item: item,
                      maxStock: cart.stockOf(item.productId),
                      syncing: cart.isSyncing(item.productId),
                      busy: cart.isBusy(item.productId) || clearing,
                    ),
                  ),
                const SizedBox(height: 4),
                PriceDetailsCard.fromCart(cart.cart!.effectiveSummary, itemCount: units),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 15, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Text('Secure checkout', style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 14),
                const TrustBadges(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({required this.item, required this.maxStock, required this.syncing, required this.busy});

  final CartItem item;
  final int? maxStock;
  final bool syncing;
  final bool busy;

  bool get _atMax => maxStock != null && item.quantity >= maxStock!;

  void _change(BuildContext context, int delta) {
    final warning = context.read<CartProvider>().changeQuantity(item.productId, delta);
    if (warning != null) showAppSnack(context, warning);
  }

  Future<void> _remove(BuildContext context) async {
    try {
      await context.read<CartProvider>().remove(item.productId);
    } on ApiException catch (e) {
      if (context.mounted) showAppSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final name = (item.productName ?? '').trim().isEmpty ? 'Product' : item.productName!;

    return Opacity(
      opacity: busy ? 0.6 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => AppRoutes.openProduct(context, item.productId),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 88,
                    height: 88,
                    color: Colors.white,
                    padding: const EdgeInsets.all(6),
                    child: NetImage(item.productImage, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text.rich(TextSpan(children: [
                                  TextSpan(
                                    text: formatPrice(item.unitPrice, forceDecimals: item.unitPrice % 1 != 0),
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  TextSpan(
                                    text: ' each',
                                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                                  ),
                                ])),
                                if (maxStock != null) ...[
                                  const SizedBox(height: 4),
                                  if (_atMax)
                                    TonePill(label: 'Only $maxStock in stock', tone: Tone.yellow, small: true)
                                  else
                                    Text('In stock',
                                        style: TextStyle(fontSize: 12, color: Tone.green.foreground(context))),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 32,
                            height: 32,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: 'Remove item',
                              onPressed: busy ? null : () => _remove(context),
                              icon: Icon(Icons.delete_outline_rounded, color: scheme.error, size: 20),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _Stepper(
                            quantity: item.quantity,
                            enabled: !busy,
                            canIncrease: !_atMax,
                            onMinus: () => _change(context, -1),
                            onPlus: () => _change(context, 1),
                          ),
                          if (syncing) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: AppColors.brandYellow, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 4),
                            Text('Saving...', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                          ],
                          const Spacer(),
                          Text(formatPrice(item.lineTotal),
                              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.quantity,
    required this.enabled,
    required this.canIncrease,
    required this.onMinus,
    required this.onPlus,
  });

  final int quantity;
  final bool enabled;
  final bool canIncrease;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(
            context,
            quantity > 1 ? Icons.remove_rounded : Icons.delete_outline_rounded,
            quantity > 1 ? 'Decrease quantity' : 'Remove item',
            enabled ? onMinus : null,
          ),
          SizedBox(
            width: 30,
            child: Center(child: Text('$quantity', style: const TextStyle(fontWeight: FontWeight.w700))),
          ),
          _btn(context, Icons.add_rounded, 'Increase quantity', enabled && canIncrease ? onPlus : null),
        ],
      ),
    );
  }

  Widget _btn(BuildContext context, IconData icon, String tooltip, VoidCallback? onTap) => Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onTap,
          radius: 20,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Icon(icon,
                size: 18, color: onTap == null ? Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.35) : null),
          ),
        ),
      );
}

class _CheckoutBar extends StatelessWidget {
  const _CheckoutBar({required this.total, required this.busy, required this.onCheckout});

  final double total;
  final bool busy;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatPrice(total, forceDecimals: true),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  Text('Total incl. GST', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                ],
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.brandYellow, foregroundColor: Colors.black),
              onPressed: busy ? null : onCheckout,
              icon: busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(busy ? 'Processing...' : 'Proceed to checkout'),
            ),
          ],
        ),
      ),
    );
  }
}
