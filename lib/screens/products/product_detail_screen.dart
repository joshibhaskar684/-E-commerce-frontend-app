import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/payment.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../services/product_service.dart';
import '../../widgets/net_image.dart';
import '../../widgets/price_row.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../account/wishlist_screen.dart';
import '../ai/ai_chat_screen.dart';
import '../routes.dart';

/// Product page (website: app/(public)/products/[productid]/ProductDetailsClient.jsx)
/// Data: GET /products/{productId}
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.productId, this.preview});

  final String productId;

  /// Card data already on screen, shown instantly while details load.
  final ProductSummary? preview;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Future<ProductDetail> _future;
  bool _adding = false;
  bool _buying = false;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ProductService().getProductDetails(widget.productId).then((p) {
      // Lets the cart page stop "+" at the available stock.
      if (mounted && p.id.isNotEmpty) context.read<CartProvider>().rememberStock(p.id, p.quantity);
      return p;
    });
  }

  /// Website "Add to cart" → POST /cart/item/add, then the "Added to your
  /// cart" pop-up.
  Future<void> _addToCart(ProductDetail product) async {
    if (!product.inStock) {
      showAppSnack(context, 'This product is currently out of stock.');
      return;
    }
    final loggedIn = await AppRoutes.ensureLoggedIn(context, reason: 'Please login first to add items to your cart');
    if (!loggedIn || !mounted) return;
    final cart = context.read<CartProvider>();
    if (!cart.contains(product.id)) {
      setState(() => _adding = true);
      try {
        await cart.add(product);
      } on ApiException catch (e) {
        if (mounted) showAppSnack(context, e.message);
        return;
      } finally {
        if (mounted) setState(() => _adding = false);
      }
    }
    if (mounted) _showAddedSheet(product);
  }

  /// Website "Buy now": adds one to the cart and opens the cart.
  Future<void> _buyNow(ProductDetail product) async {
    if (!product.inStock) {
      showAppSnack(context, 'This product is currently out of stock.');
      return;
    }
    final loggedIn = await AppRoutes.ensureLoggedIn(context, reason: 'Please login first to proceed with purchase');
    if (!loggedIn || !mounted) return;
    final cart = context.read<CartProvider>();
    if (!cart.contains(product.id)) {
      setState(() => _buying = true);
      try {
        await cart.add(product);
      } on ApiException catch (e) {
        if (mounted) showAppSnack(context, e.message);
        return;
      } finally {
        if (mounted) setState(() => _buying = false);
      }
    }
    if (mounted) AppRoutes.goToCart(context);
  }

  /// In-cart stepper: PUT /cart/item right away (quantity 0 removes it).
  Future<void> _changeQuantity(ProductDetail product, int delta) async {
    if (!context.read<AuthProvider>().isLoggedIn) {
      showAppSnack(context, 'Please login first to update cart');
      return;
    }
    final cart = context.read<CartProvider>();
    final current = cart.quantityOf(product.id);
    final max = product.quantity;
    if (delta > 0 && max != null && current >= max) {
      showAppSnack(context, 'Cannot add more. Only $max items available in stock.');
      return;
    }
    setState(() => _updating = true);
    try {
      await cart.updateQuantity(product.id, current + delta);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  void _showAddedSheet(ProductDetail product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _AddedToCartSheet(
        product: product,
        onViewCart: () {
          Navigator.pop(sheetContext);
          AppRoutes.goToCart(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ProductDetail>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return _LoadingView(preview: widget.preview);
        if (snap.hasError || snap.data == null || snap.data!.id.isEmpty) {
          final error = snap.error;
          final notFound = snap.data?.id.isEmpty == true || (error is ApiException && error.isNotFound);
          return Scaffold(
            appBar: AppBar(),
            body: notFound
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Product not found',
                    message: 'The item you are looking for is currently unavailable or does not exist.',
                    actionLabel: 'Continue shopping',
                    onAction: () => Navigator.of(context).pop(),
                  )
                : ErrorView(error: error ?? 'Unknown error', onRetry: () => setState(_load)),
          );
        }
        final product = snap.data!;
        return _DetailView(
          product: product,
          adding: _adding,
          buying: _buying,
          updating: _updating,
          onAddToCart: () => _addToCart(product),
          onBuyNow: () => _buyNow(product),
          onDecrease: () => _changeQuantity(product, -1),
          onIncrease: () => _changeQuantity(product, 1),
          onShowCartDetails: () => _showAddedSheet(product),
        );
      },
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({
    required this.product,
    required this.adding,
    required this.buying,
    required this.updating,
    required this.onAddToCart,
    required this.onBuyNow,
    required this.onDecrease,
    required this.onIncrease,
    required this.onShowCartDetails,
  });

  final ProductDetail product;
  final bool adding;
  final bool buying;
  final bool updating;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onShowCartDetails;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wished = context.select<WishlistProvider, bool>((w) => w.contains(product.id));
    final cartCount = context.select<CartProvider, int>((c) => c.count);
    final units = context.select<CartProvider, int>((c) => c.unitCount);
    final cartQty = context.select<CartProvider, int>((c) => c.quantityOf(product.id));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: width.clamp(280, 460),
            backgroundColor: Theme.of(context).colorScheme.surface,
            leading: const Padding(padding: EdgeInsets.all(6), child: _CircleBack()),
            actions: [
              _CircleAction(
                icon: wished ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: wished ? const Color(0xFFE11D48) : null,
                tooltip: wished ? 'Remove from wishlist' : 'Save to wishlist',
                onTap: () => toggleWishlist(context, product.toSummary()),
              ),
              _CircleAction(
                icon: Icons.shopping_bag_outlined,
                tooltip: 'Cart',
                badge: cartCount,
                onTap: () => AppRoutes.goToCart(context),
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _Gallery(images: product.images),
            ),
          ),
          SliverList.list(
            children: [
              const PromoStrip(
                icon: Icons.local_shipping_outlined,
                text: 'Free delivery on every order · Easy 7-day returns',
              ),
              _HeaderCard(product: product),
              if (cartQty > 0)
                _InCartNotice(
                  quantity: cartQty,
                  totalUnits: units,
                  onDetails: onShowCartDetails,
                  onViewCart: () => AppRoutes.goToCart(context),
                ),
              _ServicesCard(product: product),
              const _CouponsCard(),
              _DescriptionCard(text: product.description ?? ''),
              if (product.specifications.isNotEmpty) _SpecsCard(specs: product.specifications),
              _RatingsCard(product: product),
              const SizedBox(height: 24),
            ],
          ),
        ],
      ),
      bottomNavigationBar: _BuyBar(
        inStock: product.inStock,
        cartQuantity: cartQty,
        maxStock: product.quantity,
        adding: adding,
        buying: buying,
        updating: updating,
        onAddToCart: onAddToCart,
        onBuyNow: onBuyNow,
        onDecrease: onDecrease,
        onIncrease: onIncrease,
      ),
    );
  }
}

/// "Added to your cart" pop-up (website cart modal on the product page).
class _AddedToCartSheet extends StatelessWidget {
  const _AddedToCartSheet({required this.product, required this.onViewCart});

  final ProductDetail product;
  final VoidCallback onViewCart;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final qty = cart.quantityOf(product.id);
    final image = cart.cart?.itemOf(product.id)?.productImage ?? product.primaryImage;
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(color: AppColors.brandYellow, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, size: 18, color: Colors.black),
                ),
                const SizedBox(width: 10),
                Text('Added to your cart', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 64,
                      height: 64,
                      color: Colors.white,
                      padding: const EdgeInsets.all(6),
                      child: NetImage(image, fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('${formatPrice(product.price)} each · Qty $qty',
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  InfoRow(label: 'Items in cart', value: '${cart.unitCount}'),
                  const Divider(height: 12),
                  InfoRow(
                    label: 'This item subtotal',
                    value: formatPrice((product.price ?? 0) * qty),
                    bold: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Continue shopping'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.brandYellow, foregroundColor: Colors.black),
                    onPressed: onViewCart,
                    icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: const Text('View cart'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Green "2 in your cart · 5 items total" bar.
class _InCartNotice extends StatelessWidget {
  const _InCartNotice({
    required this.quantity,
    required this.totalUnits,
    required this.onDetails,
    required this.onViewCart,
  });

  final int quantity;
  final int totalUnits;
  final VoidCallback onDetails;
  final VoidCallback onViewCart;

  @override
  Widget build(BuildContext context) {
    final green = Tone.green.foreground(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: Tone.green.background(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: green.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, size: 18, color: green),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$quantity in your cart · $totalUnits ${totalUnits == 1 ? 'item' : 'items'} total',
              style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          TextButton(onPressed: onDetails, child: const Text('Details')),
          TextButton.icon(
            onPressed: onViewCart,
            icon: const Icon(Icons.shopping_bag_outlined, size: 16),
            label: const Text('View cart'),
          ),
        ],
      ),
    );
  }
}

// ── Image gallery ───────────────────────────────────────────────────────────

class _Gallery extends StatefulWidget {
  const _Gallery({required this.images});
  final List<String> images;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images.isEmpty ? const <String?>[null] : widget.images;
    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            PageView.builder(
              itemCount: images.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => GestureDetector(
                onTap: images[i] == null
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(
                          fullscreenDialog: true,
                          builder: (_) => _FullscreenGallery(images: widget.images, initial: i),
                        )),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 56, 32, 36),
                  child: NetImage(images[i], fit: BoxFit.contain),
                ),
              ),
            ),
            if (images.length > 1)
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(images.length, (i) {
                    final active = i == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active ? AppColors.navy : const Color(0xFFCBD2DC),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenGallery extends StatelessWidget {
  const _FullscreenGallery({required this.images, required this.initial});
  final List<String> images;
  final int initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
      body: PageView.builder(
        controller: PageController(initialPage: initial),
        itemCount: images.length,
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 4,
          child: Center(child: NetImage(images[i], fit: BoxFit.contain)),
        ),
      ),
    );
  }
}

class _CircleBack extends StatelessWidget {
  const _CircleBack();

  @override
  Widget build(BuildContext context) => _CircleAction(
        icon: Icons.arrow_back_rounded,
        tooltip: 'Back',
        onTap: () => Navigator.of(context).maybePop(),
      );
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({required this.icon, required this.onTap, this.tooltip, this.color, this.badge = 0});

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? color;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 1.5,
        shadowColor: Colors.black26,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          icon: Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            child: Icon(icon, color: color ?? AppColors.navy, size: 22),
          ),
        ),
      ),
    );
  }
}

// ── Info sections ───────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  const _Section({required this.child, this.title});
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(title!, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final qty = product.quantity ?? 0;

    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (product.brand != null)
            Text(
              product.brand!.toUpperCase(),
              style: t.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          const SizedBox(height: 4),
          Text(product.name, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600, height: 1.25)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if ((product.averageRating ?? 0) > 0) RatingBadge(rating: product.averageRating!),
              Text(
                (product.totalReviews ?? 0) > 0 ? '${product.totalReviews} ratings & reviews' : 'No ratings yet',
                style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('✓ Quick Assured',
                    style: t.labelSmall?.copyWith(color: AppColors.info, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PriceRow(price: product.price, originalPrice: product.originalPrice, large: true),
          const SizedBox(height: 8),
          if (!product.inStock)
            Text('Currently out of stock',
                style: t.bodyMedium?.copyWith(color: Tone.red.foreground(context), fontWeight: FontWeight.w600))
          else if (qty <= 5)
            Text('Only $qty left in stock',
                style: t.bodyMedium?.copyWith(color: Tone.yellow.foreground(context), fontWeight: FontWeight.w600))
          else
            Text('In stock',
                style: t.bodyMedium?.copyWith(color: Tone.green.foreground(context), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// "Coupons for this order" — the codes accepted at checkout.
class _CouponsCard extends StatelessWidget {
  const _CouponsCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_offer_outlined, size: 18),
              SizedBox(width: 8),
              Text('Coupons for this order', style: TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          for (final (code, text) in Coupons.featured)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Tone.yellow.background(context),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      code,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Tone.yellow.foreground(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text, style: TextStyle(color: scheme.onSurfaceVariant))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ServicesCard extends StatelessWidget {
  const _ServicesCard({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = (product.deliveryDays ?? 0) > 0 ? product.deliveryDays! : 3;
    final returnDays = (product.returnDay ?? 0) > 0 ? product.returnDay! : 7;
    final services = <(IconData, String, String)>[
      (Icons.local_shipping_outlined, product.freeShipping == false ? 'Delivery' : 'Free delivery', 'In $days days'),
      (Icons.autorenew_rounded, '$returnDays-day returns', 'Easy return policy'),
      (Icons.payments_outlined, 'Cash on Delivery', 'Or pay online with Razorpay'),
      (Icons.headset_mic_outlined, '24×7 support', "We're here to help"),
    ];
    final hasColor = product.color != null && product.color!.trim().isNotEmpty;

    Widget service((IconData, String, String) s) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(10)),
              child: Icon(s.$1, size: 18, color: scheme.onSecondaryContainer),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.$2, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  Text(s.$3, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        );

    return _Section(
      title: 'Delivery & services',
      child: Column(
        children: [
          for (var i = 0; i < services.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: service(services[i])),
                  const SizedBox(width: 10),
                  Expanded(child: service(services[i + 1])),
                ],
              ),
            ),
          if (hasColor || product.sellerId != null) ...[
            const Divider(height: 16),
            if (hasColor)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(width: 72, child: Text('Color', style: TextStyle(color: scheme.onSurfaceVariant))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        border: Border.all(color: scheme.outlineVariant),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: _parseColor(product.color!) ?? scheme.outline,
                              shape: BoxShape.circle,
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(capitalize(product.color!),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (product.sellerId != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(width: 72, child: Text('Seller', style: TextStyle(color: scheme.onSurfaceVariant))),
                    const Icon(Icons.storefront_outlined, size: 16),
                    const SizedBox(width: 6),
                    Text('Seller #${product.sellerId}', style: const TextStyle(fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
          ],
          const Divider(height: 20),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.support_agent_rounded, size: 20, color: scheme.onSecondaryContainer),
            ),
            title: const Text('Questions about this product?', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Ask Ayira AI, 24×7'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => AppRoutes.push(
              context,
              AiChatScreen(
                initialPrompt:
                    'Tell me about "${product.name}"${product.brand != null ? ' by ${product.brand}' : ''}. Is it worth buying?',
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color? _parseColor(String name) {
    const named = {
      'black': Colors.black,
      'white': Colors.white,
      'red': Colors.red,
      'blue': Colors.blue,
      'green': Colors.green,
      'yellow': Colors.yellow,
      'orange': Colors.orange,
      'purple': Colors.purple,
      'pink': Colors.pink,
      'grey': Colors.grey,
      'gray': Colors.grey,
      'brown': Colors.brown,
      'navy': AppColors.navy,
      'silver': Color(0xFFC0C0C0),
      'gold': Color(0xFFD4AF37),
    };
    final key = name.trim().toLowerCase();
    if (named.containsKey(key)) return named[key];
    for (final entry in named.entries) {
      if (key.contains(entry.key)) return entry.value;
    }
    final hex = key.replaceFirst('#', '');
    if (RegExp(r'^[0-9a-f]{6}$').hasMatch(hex)) return Color(int.parse('ff$hex', radix: 16));
    return null;
  }
}

class _DescriptionCard extends StatefulWidget {
  const _DescriptionCard({required this.text});
  final String text;

  @override
  State<_DescriptionCard> createState() => _DescriptionCardState();
}

class _DescriptionCardState extends State<_DescriptionCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final text = widget.text.trim().isEmpty ? 'No description provided.' : widget.text;
    final long = text.length > 260;
    return _Section(
      title: 'Product description',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: Text(
              text,
              maxLines: _expanded || !long ? null : 5,
              overflow: _expanded || !long ? null : TextOverflow.ellipsis,
              style: t.bodyMedium?.copyWith(height: 1.5),
            ),
          ),
          if (long)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Show less' : 'Read more'),
            ),
        ],
      ),
    );
  }
}

class _SpecsCard extends StatelessWidget {
  const _SpecsCard({required this.specs});
  final Map<String, dynamic> specs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = specs.entries.toList();
    return _Section(
      title: 'Specifications',
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            for (var i = 0; i < entries.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: i.isEven ? scheme.surfaceContainerLow : null,
                  border: i == entries.length - 1 ? null : Border(bottom: BorderSide(color: scheme.outlineVariant)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(prettyCategory(entries[i].key), style: TextStyle(color: scheme.onSurfaceVariant)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Text(_valueText(entries[i].value), style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _valueText(dynamic v) {
    if (v is List) return v.join(', ');
    if (v is Map) return v.entries.map((e) => '${e.key}: ${e.value}').join(', ');
    return '$v';
  }
}

class _RatingsCard extends StatelessWidget {
  const _RatingsCard({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final rating = product.averageRating ?? 0;
    final total = product.totalReviews ?? 0;
    return _Section(
      title: 'Ratings & reviews',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(rating.toStringAsFixed(1), style: t.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StarRating(rating: rating.roundToDouble(), size: 20),
                    const SizedBox(height: 2),
                    Text(
                      total > 0 ? 'Based on $total ratings' : 'Be the first to rate this product',
                      style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => AppRoutes.openReviews(context, productId: product.id, productName: product.name),
                  child: const Text('All reviews'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.brandYellow, foregroundColor: Colors.black),
                  onPressed: () => AppRoutes.openReviews(
                    context,
                    productId: product.id,
                    productName: product.name,
                    write: true,
                  ),
                  child: const Text('Rate product'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Bottom bar ──────────────────────────────────────────────────────────────

class _BuyBar extends StatelessWidget {
  const _BuyBar({
    required this.inStock,
    required this.cartQuantity,
    required this.maxStock,
    required this.adding,
    required this.buying,
    required this.updating,
    required this.onAddToCart,
    required this.onBuyNow,
    required this.onDecrease,
    required this.onIncrease,
  });

  final bool inStock;
  final int cartQuantity;
  final int? maxStock;
  final bool adding;
  final bool buying;
  final bool updating;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inCart = cartQuantity > 0;
    final busy = adding || buying || updating;
    final atMax = maxStock != null && cartQuantity >= maxStock!;

    Widget spinner() => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: !inStock && !inCart
            ? const FilledButton(onPressed: null, child: Text('Currently out of stock'))
            : Row(
                children: [
                  Expanded(
                    child: inCart
                        ? _InCartStepper(
                            quantity: cartQuantity,
                            updating: updating,
                            canIncrease: !atMax && !busy,
                            canDecrease: !busy,
                            onDecrease: onDecrease,
                            onIncrease: onIncrease,
                          )
                        : OutlinedButton.icon(
                            onPressed: busy ? null : onAddToCart,
                            icon: adding ? spinner() : const Icon(Icons.add_shopping_cart_rounded),
                            label: Text(adding ? 'Adding...' : 'Add to cart'),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.brandYellow,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: busy || !inStock ? null : onBuyNow,
                      icon: buying ? spinner() : const Icon(Icons.bolt_rounded),
                      label: Text(buying ? 'Buying...' : 'Buy now'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// "− IN CART 2 +" pill shown once the product is in the cart.
class _InCartStepper extends StatelessWidget {
  const _InCartStepper({
    required this.quantity,
    required this.updating,
    required this.canIncrease,
    required this.canDecrease,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int quantity;
  final bool updating;
  final bool canIncrease;
  final bool canDecrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 52,
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: quantity <= 1 ? 'Remove from cart' : 'Decrease quantity',
            onPressed: canDecrease ? onDecrease : null,
            icon: Icon(quantity <= 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, size: 20),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('IN CART',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: scheme.onSurfaceVariant,
                    )),
                Text(updating ? '…' : '$quantity', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ],
            ),
          ),
          IconButton(
            tooltip: canIncrease ? 'Increase quantity' : 'Maximum stock reached',
            onPressed: canIncrease ? onIncrease : null,
            icon: const Icon(Icons.add_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

// ── Loading state ───────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView({this.preview});
  final ProductSummary? preview;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final p = preview;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        children: [
          Container(
            color: Colors.white,
            height: width.clamp(240, 380) - 60,
            padding: const EdgeInsets.all(32),
            child: p?.image != null ? NetImage(p!.image, fit: BoxFit.contain) : const ShimmerBox(radius: 16),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p != null) ...[
                  Text(p.name, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  PriceRow(price: p.price, originalPrice: p.originalPrice, large: true),
                ] else ...[
                  const ShimmerBox(height: 22, radius: 6),
                  const SizedBox(height: 10),
                  const ShimmerBox(width: 140, height: 28, radius: 6),
                ],
                const SizedBox(height: 24),
                const ShimmerBox(height: 90, radius: 12),
                const SizedBox(height: 12),
                const ShimmerBox(height: 140, radius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
