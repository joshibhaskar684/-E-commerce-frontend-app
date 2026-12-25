import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/home_data.dart';
import '../../models/product.dart';
import '../../providers/paged_products.dart';
import '../../services/product_service.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../routes.dart';

enum _Mode { all, category, search }

/// Website: components/Products/Sidebar/components/SortOption.jsx
enum ProductSort {
  relevance('Relevance'),
  priceLowHigh('Price: Low to High'),
  priceHighLow('Price: High to Low'),
  discount('Biggest Discount');

  const ProductSort(this.label);
  final String label;
}

/// Product grid for:
///   all products   → GET /products/page                (website /products)
///   a category     → GET /products/page/category/main  (website /products?category=)
///   a search query → GET /products/page/query/main     (website /search?query=)
class ProductListScreen extends StatefulWidget {
  const ProductListScreen.all({super.key})
      : _mode = _Mode.all,
        value = '',
        title = null;

  const ProductListScreen.category({super.key, required String category, this.title})
      : _mode = _Mode.category,
        value = category;

  const ProductListScreen.search({super.key, required String query})
      : _mode = _Mode.search,
        value = query,
        title = null;

  final _Mode _mode;
  final String value;
  final String? title;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final _service = ProductService();
  late PagedProducts _pager;
  ProductSort _sort = ProductSort.relevance;

  /// Category chips switch the list in place, like the website links do.
  late _Mode _mode = widget._mode;
  late String _value = widget.value;
  late String? _customTitle = widget.title;

  @override
  void initState() {
    super.initState();
    _pager = _createPager();
  }

  PagedProducts _createPager() {
    final mode = _mode;
    final value = _value;
    return PagedProducts((page) {
      switch (mode) {
        case _Mode.all:
          return _service.getProducts(pageNo: page);
        case _Mode.category:
          return _service.getProductsByCategory(category: value, pageNo: page);
        case _Mode.search:
          return _service.searchProducts(query: value, pageNo: page);
      }
    })
      ..loadMore();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  HomeCategory? get _activeChip {
    if (_mode != _Mode.category) return null;
    for (final c in HomeData.categories) {
      if (c.category.toLowerCase() == _value.toLowerCase()) return c;
    }
    return null;
  }

  String get _title => switch (_mode) {
        _Mode.all => 'All Products',
        _Mode.category => _customTitle ?? _activeChip?.name ?? prettyCategory(_value),
        _Mode.search => '"$_value"',
      };

  void _selectCategory(HomeCategory? chip) {
    final mode = chip == null ? _Mode.all : _Mode.category;
    final value = chip?.category ?? '';
    if (mode == _mode && value.toLowerCase() == _value.toLowerCase()) return;
    final old = _pager;
    setState(() {
      _mode = mode;
      _value = value;
      _customTitle = chip?.name;
      _pager = _createPager();
    });
    // The list still listens to the old pager until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Sorting is applied to the products loaded so far (the backend page
  /// endpoints don't take a sort parameter — the website does the same).
  List<ProductSummary> get _sorted {
    final list = [..._pager.items];
    int byPrice(ProductSummary a, ProductSummary b) => (a.price ?? 0).compareTo(b.price ?? 0);
    switch (_sort) {
      case ProductSort.relevance:
        break;
      case ProductSort.priceLowHigh:
        list.sort(byPrice);
      case ProductSort.priceHighLow:
        list.sort((a, b) => byPrice(b, a));
      case ProductSort.discount:
        list.sort((a, b) => b.discount.compareTo(a.discount));
    }
    return list;
  }

  Future<void> _chooseSort() async {
    final choice = await showModalBottomSheet<ProductSort>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Sort by',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            RadioGroup<ProductSort>(
              groupValue: _sort,
              onChanged: (v) => Navigator.pop(context, v),
              child: Column(
                children: [
                  for (final s in ProductSort.values) RadioListTile<ProductSort>(value: s, title: Text(s.label)),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice != null) setState(() => _sort = choice);
  }

  Widget _chips() {
    final active = _activeChip;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final chip in <HomeCategory?>[null, ...HomeData.categories]) ...[
            ChoiceChip(
              showCheckmark: false,
              label: Text(chip?.name ?? 'All'),
              selected: chip == null ? _mode == _Mode.all : identical(chip, active),
              selectedColor: AppColors.brandYellow,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: (chip == null ? _mode == _Mode.all : identical(chip, active)) ? Colors.black : null,
              ),
              shape: const StadiumBorder(),
              onSelected: (_) => _selectCategory(chip),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showChips = _mode != _Mode.search;
    return Scaffold(
      appBar: AppBar(
        title: Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => AppRoutes.openSearch(context),
          ),
          IconButton(tooltip: 'Sort products', icon: const Icon(Icons.sort_rounded), onPressed: _chooseSort),
        ],
      ),
      body: ListenableBuilder(
        listenable: _pager,
        builder: (context, _) {
          final header = <Widget>[
            const PromoStrip(icon: Icons.local_shipping_outlined, text: 'Free delivery on every order · Easy 7-day returns'),
            if (showChips) ...[const SizedBox(height: 12), _chips()],
          ];

          if (_pager.items.isEmpty && _pager.error != null) {
            return Column(
              children: [...header, Expanded(child: ErrorView(error: _pager.error!, onRetry: _pager.refresh))],
            );
          }
          if (_pager.isEmpty) {
            return Column(
              children: [
                ...header,
                Expanded(
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No products found',
                    message: switch (_mode) {
                      _Mode.search => 'We couldn\'t find anything for "$_value". Try a different keyword.',
                      _Mode.category =>
                        'We don\'t have any ${_title.toLowerCase()} products yet. Try another category.',
                      _Mode.all => 'There are no products here yet. Please check back later.',
                    },
                    actionLabel: _mode == _Mode.all ? null : 'Browse all products',
                    onAction: _mode == _Mode.search
                        ? () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute(builder: (_) => const ProductListScreen.all()),
                            )
                        : () => _selectCategory(null),
                  ),
                ),
              ],
            );
          }
          final items = _sorted;
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels > n.metrics.maxScrollExtent - 500) _pager.loadMore();
              return false;
            },
            child: RefreshIndicator(
              onRefresh: _pager.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: Column(children: header)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _pager.isFirstLoad
                                  ? 'Loading products…'
                                  : '${_pager.totalElements} ${_pager.totalElements == 1 ? 'product' : 'products'}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.sort_rounded, size: 18),
                            label: Text(_sort.label),
                            onPressed: _chooseSort,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid(
                      gridDelegate: productGridDelegate(context),
                      delegate: _pager.isFirstLoad
                          ? SliverChildBuilderDelegate((_, _) => const ProductCardSkeleton(), childCount: 6)
                          : SliverChildBuilderDelegate(
                              (_, i) => ProductCard(product: items[i]),
                              childCount: items.length,
                            ),
                    ),
                  ),
                  if (!_pager.isFirstLoad) SliverToBoxAdapter(child: PagerFooter(pager: _pager)),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
