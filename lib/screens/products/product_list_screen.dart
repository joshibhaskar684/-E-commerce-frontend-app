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
import 'product_filter_sheet.dart';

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

  /// Category chips and the Filters sheet switch the list in place, like the
  /// website links do.
  late _Mode _mode = widget._mode;
  late String _value = widget.value;
  late String? _customTitle = widget.title;

  /// Filters applied on the phone to the products loaded so far: the API has
  /// no brand filter, and a search cannot be combined with a category.
  String? _brand;
  String? _searchCategory;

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

  /// The category narrowing the list, whether the server or the phone applies it.
  String? get _category => switch (_mode) {
        _Mode.all => null,
        _Mode.category => _value,
        _Mode.search => _searchCategory,
      };

  bool get _filteringOnPhone => _brand != null || _searchCategory != null;

  void _selectCategory(HomeCategory? chip) {
    final mode = chip == null ? _Mode.all : _Mode.category;
    final value = chip?.category ?? '';
    if (mode == _mode && sameText(value, _value)) return;
    _switchList(mode, value, title: chip?.name);
  }

  /// Loads a different list. The brand filter is dropped unless [brand] keeps
  /// it, because each category has its own brands.
  void _switchList(_Mode mode, String value, {String? title, String? brand}) {
    final old = _pager;
    setState(() {
      _mode = mode;
      _value = value;
      _customTitle = title;
      _brand = brand;
      _searchCategory = null;
      _pager = _createPager();
    });
    // The list still listens to the old pager until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Website: the "Filters" button next to the sort menu.
  Future<void> _openFilters() async {
    final chosen = await showProductFilterSheet(
      context,
      current: ProductFilters(category: _category, brand: _brand),
      categoryLabel: _mode == _Mode.category ? _title : _searchCategory,
      brands: brandsOf(_pager.items),
    );
    if (chosen == null || !mounted) return;
    if (_mode == _Mode.search) {
      setState(() {
        _searchCategory = chosen.category;
        _brand = chosen.brand;
      });
      return;
    }
    final category = chosen.category;
    final sameList = category == null ? _mode == _Mode.all : _mode == _Mode.category && sameText(category, _value);
    if (sameList) {
      setState(() => _brand = chosen.brand);
    } else if (category == null) {
      _switchList(_Mode.all, '', brand: chosen.brand);
    } else {
      _switchList(_Mode.category, category, title: category, brand: chosen.brand);
    }
  }

  void _clearPhoneFilters() => setState(() {
        _brand = null;
        _searchCategory = null;
      });

  /// Loaded products that pass the phone-side filters, in the chosen order.
  /// Sorting is applied to the products loaded so far (the backend page
  /// endpoints don't take a sort parameter — the website does the same).
  List<ProductSummary> get _visible {
    final brand = _brand;
    final category = _searchCategory;
    final list = [
      for (final p in _pager.items)
        if (matchesFilters(p, brand: brand, category: category)) p,
    ];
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

  /// Product count, then the website's Sort and Filters pills, then removable
  /// chips for the filters applied on the phone.
  Widget _toolbar(BuildContext context, int shown) {
    final theme = Theme.of(context);
    final total = _pager.totalElements;
    final products = total == 1 ? 'product' : 'products';
    final activeFilters = (_brand == null ? 0 : 1) + (_searchCategory == null ? 0 : 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _pager.isFirstLoad
                ? 'Loading products…'
                : _filteringOnPhone
                    ? 'Showing $shown of $total $products'
                    : '$total $products',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _PillButton(icon: Icons.swap_vert_rounded, label: _sort.label, onPressed: _chooseSort),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _PillButton(
                  icon: Icons.tune_rounded,
                  label: activeFilters == 0 ? 'Filters' : 'Filters ($activeFilters)',
                  active: activeFilters > 0,
                  onPressed: _openFilters,
                ),
              ),
            ],
          ),
          if (activeFilters > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (_searchCategory != null)
                  InputChip(
                    label: Text('Category: $_searchCategory'),
                    deleteButtonTooltipMessage: 'Remove category filter',
                    onDeleted: () => setState(() => _searchCategory = null),
                  ),
                if (_brand != null)
                  InputChip(
                    label: Text('Brand: $_brand'),
                    deleteButtonTooltipMessage: 'Remove brand filter',
                    onDeleted: () => setState(() => _brand = null),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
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
          final items = _visible;
          final filtering = _filteringOnPhone;
          // Phone-side filters can leave only a few matches on the pages loaded
          // so far: keep fetching pages until the grid fills or the list ends.
          if (filtering && items.length < 12 && _pager.hasMore && !_pager.loading && _pager.error == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _pager.loadMore();
            });
          }
          final noMatches = filtering && items.isEmpty && !_pager.hasMore && !_pager.loading && _pager.error == null;
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              // depth 0: the product list itself, not the sideways category chips.
              if (n.depth == 0 && n.metrics.pixels > n.metrics.maxScrollExtent - 500) _pager.loadMore();
              return false;
            },
            child: RefreshIndicator(
              onRefresh: _pager.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: Column(children: header)),
                  SliverToBoxAdapter(child: _toolbar(context, items.length)),
                  if (noMatches)
                    SliverToBoxAdapter(
                      child: EmptyState(
                        icon: Icons.filter_alt_off,
                        title: 'No products match your filters',
                        message: 'Try another brand or category.',
                        actionLabel: 'Clear filters',
                        onAction: _clearPhoneFilters,
                      ),
                    )
                  else ...[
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
                  ],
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

/// Rounded pill like the website's sort and Filters buttons; yellow when on.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, required this.label, required this.onPressed, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        foregroundColor: active ? Colors.black : scheme.onSurface,
        backgroundColor: active ? AppColors.brandYellow : null,
        side: BorderSide(color: active ? AppColors.brandYellow : scheme.outlineVariant),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    );
  }
}
