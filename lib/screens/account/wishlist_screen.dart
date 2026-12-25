import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/net_image.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/state_views.dart';
import '../routes.dart';

/// Heart button on product cards and the product page (website
/// redux-store/wishList/action.js). Asks for a login when needed.
void toggleWishlist(BuildContext context, ProductSummary product) {
  final wishlist = context.read<WishlistProvider>();
  if (!context.read<AuthProvider>().isLoggedIn || !wishlist.isActive) {
    showAppSnack(
      context,
      'Please login first to save items to your wishlist',
      actionLabel: 'LOGIN',
      onAction: () => AppRoutes.ensureLoggedIn(context),
    );
    return;
  }
  final saved = wishlist.toggle(product);
  showAppSnack(context, saved ? 'Saved to your wishlist' : 'Removed from your wishlist');
}

/// My Wishlist (website: app/(public)/(account)/account/wishlist/page.jsx).
/// Kept on the phone per user, like the website keeps it in localStorage.
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  String? _movingId;

  /// Adds the product to the cart, then drops it from the wishlist.
  Future<void> _moveToCart(WishlistItem item) async {
    setState(() => _movingId = item.productId);
    try {
      await context.read<CartProvider>().addProduct(
            productId: item.productId,
            name: item.name,
            image: item.image.isEmpty ? null : item.image,
            price: item.price,
          );
      if (!mounted) return;
      context.read<WishlistProvider>().remove(item.productId);
      showAppSnack(
        context,
        '${item.name} added to cart successfully!',
        actionLabel: 'VIEW CART',
        onAction: () => AppRoutes.goToCart(context),
      );
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _movingId = null);
    }
  }

  void _remove(WishlistItem item) {
    context.read<WishlistProvider>().remove(item.productId);
    showAppSnack(context, 'Removed from your wishlist');
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.select<AuthProvider, bool>((a) => a.isLoggedIn);
    final items = context.watch<WishlistProvider>().items;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    if (!loggedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Wishlist')),
        body: EmptyState(
          icon: Icons.favorite_border_rounded,
          title: 'Login to see your wishlist',
          message: 'Please login first to save items to your wishlist',
          actionLabel: 'Login / Sign up',
          onAction: () => AppRoutes.ensureLoggedIn(context),
        ),
      );
    }
    if (items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Wishlist')),
        body: EmptyState(
          icon: Icons.favorite_border_rounded,
          title: 'Your wishlist is empty',
          message: 'Tap the heart on any product to save it here for later.',
          actionLabel: 'Explore products',
          onAction: () => AppRoutes.openAllProducts(context),
        ),
      );
    }

    var totalValue = 0.0;
    var totalSavings = 0.0;
    for (final i in items) {
      totalValue += i.price;
      totalSavings += i.savings;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My Wishlist')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const PromoStrip(icon: Icons.favorite_border_rounded, text: 'Save now, buy later · Free delivery on every order'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${items.length} ${items.length == 1 ? 'item' : 'items'} saved for later',
                        style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    TextButton(
                      onPressed: () => AppRoutes.openAllProducts(context),
                      child: const Text('Continue shopping'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _WishlistCard(
                      item: item,
                      moving: _movingId == item.productId,
                      onMove: _movingId == null ? () => _moveToCart(item) : null,
                      onRemove: _movingId == item.productId ? null : () => _remove(item),
                    ),
                  ),
                const SizedBox(height: 4),
                Card(
                  color: scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Wishlist summary', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        InfoRow(label: 'Saved items', value: '${items.length}'),
                        if (totalSavings > 0)
                          InfoRow(
                            label: 'You save',
                            value: formatPrice(totalSavings, forceDecimals: true),
                            valueColor: Tone.green.foreground(context),
                          ),
                        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text('Total value', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                            ),
                            Text(formatPrice(totalValue, forceDecimals: true),
                                style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('Prices are from when you saved each item and may have changed.',
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.brandYellow,
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () => AppRoutes.goToCart(context),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('Go to cart'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const TrustBadges(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WishlistCard extends StatelessWidget {
  const _WishlistCard({required this.item, required this.moving, required this.onMove, required this.onRemove});

  final WishlistItem item;
  final bool moving;
  final VoidCallback? onMove;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final hasOriginal = item.originalPrice > item.price;
    return Opacity(
      opacity: moving ? 0.6 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => AppRoutes.openProduct(context, item.productId, preview: item.toSummary()),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 92,
                    height: 92,
                    color: Colors.white,
                    padding: const EdgeInsets.all(6),
                    child: NetImage(item.image, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(width: 12),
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
                                if (item.brand.isNotEmpty)
                                  Text(item.brand.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5,
                                        color: scheme.onSurfaceVariant,
                                      )),
                                Text(item.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: 'Remove from wishlist',
                              onPressed: onRemove,
                              icon: Icon(Icons.delete_outline_rounded, size: 20, color: scheme.error),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          Text(formatPrice(item.price, forceDecimals: true),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (hasOriginal)
                            Text(
                              formatPrice(item.originalPrice, forceDecimals: true),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          if (item.discount > 0)
                            Text('${item.discount}% off',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Tone.green.foreground(context),
                                )),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text('Saved ${DateFormat('d MMM').format(item.addedAt)}',
                                style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              backgroundColor: AppColors.brandYellow,
                              foregroundColor: Colors.black,
                              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            onPressed: onMove,
                            icon: const Icon(Icons.shopping_cart_outlined, size: 17),
                            label: Text(moving ? 'Moving...' : 'Move to cart'),
                          ),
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
