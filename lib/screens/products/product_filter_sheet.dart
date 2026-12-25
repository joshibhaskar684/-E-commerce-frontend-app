import 'package:flutter/material.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../models/category_node.dart';
import '../../models/product.dart';
import '../../services/product_service.dart';

/// What the Filters sheet narrows a product list by. App version of the
/// website's Filters panel (components/Products/Sidebar/components/Filter.jsx).
///
/// * [category]: a name from GET /products/category/tree. The list endpoint
///   matches it against each product's categoryPath.
/// * [brand]: matched on the phone against the products loaded so far, because
///   the products API has no brand filter.
///
/// The website panel also lists colours, but the list API does not return a
/// product's colour, so there is nothing to filter on.
class ProductFilters {
  const ProductFilters({this.category, this.brand});

  final String? category;
  final String? brand;

  bool get isEmpty => category == null && brand == null;
}

/// Case- and space-insensitive comparison for names typed by sellers.
bool sameText(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

/// Whether [p] passes the filters that run on the phone.
bool matchesFilters(ProductSummary p, {String? brand, String? category}) =>
    (brand == null || sameText(p.brand ?? '', brand)) &&
    (category == null || p.categoryPath.any((c) => sameText(c, category)));

/// Distinct brands of [products], A to Z. The first spelling seen is kept.
List<String> brandsOf(Iterable<ProductSummary> products) {
  final seen = <String>{};
  final brands = <String>[];
  for (final p in products) {
    final brand = (p.brand ?? '').trim();
    if (brand.isNotEmpty && seen.add(brand.toLowerCase())) brands.add(brand);
  }
  brands.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return brands;
}

/// The category tree rarely changes, so it is fetched once per app run.
List<CategoryNode>? _cachedTree;

/// Opens the Filters sheet. Returns the filters to apply (empty ones clear
/// them), or null when the sheet is closed without pressing Apply.
///
/// [brands] are the choices for the Brands section and [categoryLabel] is how
/// the current category is shown (for example "Electronics" for "electronics").
/// [loadTree] replaces the backend call; tests use it.
Future<ProductFilters?> showProductFilterSheet(
  BuildContext context, {
  required ProductFilters current,
  required List<String> brands,
  String? categoryLabel,
  Future<List<CategoryNode>> Function()? loadTree,
}) =>
    showModalBottomSheet<ProductFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet(
        current: current,
        brands: brands,
        categoryLabel: categoryLabel,
        loadTree: loadTree,
      ),
    );

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.current, required this.brands, this.categoryLabel, this.loadTree});

  final ProductFilters current;
  final List<String> brands;
  final String? categoryLabel;
  final Future<List<CategoryNode>> Function()? loadTree;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _category = widget.current.category;
  late String? _categoryLabel = widget.categoryLabel ?? widget.current.category;
  late String? _brand = widget.current.brand;
  late bool _brandsOpen = widget.current.brand != null;

  /// Expanded branches of the tree. The website keeps one open at a time;
  /// any number can be open here.
  final _open = <String>{};
  late List<CategoryNode>? _tree = widget.loadTree == null ? _cachedTree : null;
  bool _failed = false;

  /// Website: toast "Please select a filter" when Apply is pressed with nothing chosen.
  String? _hint;

  @override
  void initState() {
    super.initState();
    if (_tree == null) {
      _fetchTree();
    } else {
      _revealSelection();
    }
  }

  Future<void> _fetchTree() async {
    final load = widget.loadTree;
    try {
      final tree = await (load ?? ProductService().getCategoryTree)();
      if (load == null) _cachedTree = tree;
      if (!mounted) return;
      setState(() {
        _tree = tree;
        _revealSelection();
      });
    } catch (e) {
      if (e is! ApiException) debugPrint('Category tree error: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _fetchTree();
  }

  static String _keyOf(CategoryNode node) => node.id.isNotEmpty ? node.id : node.name;

  /// Opens the branches leading to the selected category, and the category
  /// itself when it has sub-categories.
  void _revealSelection() {
    final selected = _category;
    final tree = _tree;
    if (selected == null || tree == null) return;

    List<String>? pathTo(CategoryNode node) {
      if (sameText(node.name, selected)) return node.hasChildren ? [_keyOf(node)] : const [];
      for (final child in node.children) {
        final rest = pathTo(child);
        if (rest != null) return [_keyOf(node), ...rest];
      }
      return null;
    }

    for (final root in tree) {
      final path = pathTo(root);
      if (path != null) {
        _open.addAll(path);
        return;
      }
    }
  }

  void _pickCategory(String? name) => setState(() {
        _category = name;
        _categoryLabel = name;
        _hint = null;
      });

  void _pickBrand(String? brand) => setState(() {
        _brand = brand;
        _hint = null;
      });

  void _clearAll() => setState(() {
        _category = null;
        _categoryLabel = null;
        _brand = null;
        _hint = null;
      });

  void _apply() {
    final chosen = ProductFilters(category: _category, brand: _brand);
    if (chosen.isEmpty && widget.current.isEmpty) {
      setState(() => _hint = 'Please select a filter');
      return;
    }
    Navigator.pop(context, chosen);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.4,
      maxChildSize: 1,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text('Filters', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
              children: [
                _SectionLabel('Category', color: scheme.onSurfaceVariant),
                if (_category != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: InputChip(
                        label: Text(_categoryLabel ?? _category!),
                        deleteButtonTooltipMessage: 'Remove category',
                        onDeleted: () => _pickCategory(null),
                      ),
                    ),
                  ),
                ..._treeSection(muted),
                if (widget.brands.isNotEmpty || _brand != null) ...[
                  const SizedBox(height: 20),
                  _brandsSection(scheme, muted),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_hint != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_hint!, style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600)),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _clearAll,
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text('Clear all'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _apply,
                          style: FilledButton.styleFrom(
                            shape: const StadiumBorder(),
                            minimumSize: const Size.fromHeight(46),
                            backgroundColor: AppColors.brandYellow,
                            foregroundColor: Colors.black,
                            textStyle: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          child: const Text('Apply'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _treeSection(TextStyle muted) {
    final tree = _tree;
    if (tree == null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: _failed
              ? Row(
                  children: [
                    Expanded(child: Text("Couldn't load categories.", style: muted)),
                    TextButton(onPressed: _retry, child: const Text('Retry')),
                  ],
                )
              : Row(
                  children: [
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 12),
                    Text('Loading categories…', style: muted),
                  ],
                ),
        ),
      ];
    }
    if (tree.isEmpty) {
      return [Padding(padding: const EdgeInsets.all(8), child: Text('No categories yet.', style: muted))];
    }
    return [for (final node in tree) _node(node, 0, muted)];
  }

  /// Website RecursiveFilter: a branch opens with +/−, a leaf is a checkbox.
  Widget _node(CategoryNode node, int level, TextStyle muted) {
    final indent = EdgeInsetsDirectional.only(start: 12.0 * level);
    if (!node.hasChildren) {
      final selected = _category != null && sameText(_category!, node.name);
      return Padding(
        padding: indent,
        child: _CheckRow(
          label: node.name,
          selected: selected,
          onTap: () => _pickCategory(selected ? null : node.name),
        ),
      );
    }
    final key = _keyOf(node);
    final open = _open.contains(key);
    return Padding(
      padding: indent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() {
                if (!_open.remove(key)) _open.add(key);
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        node.name,
                        style: TextStyle(fontWeight: level == 0 ? FontWeight.w700 : FontWeight.w600),
                      ),
                    ),
                    ExcludeSemantics(child: Text(open ? '−' : '+', style: muted.copyWith(fontSize: 18))),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            for (final child in node.children) _node(child, level + 1, muted),
        ],
      ),
    );
  }

  /// Website Colors/Brands accordion, filled with the brands actually loaded.
  Widget _brandsSection(ColorScheme scheme, TextStyle muted) {
    final selected = _brand;
    final brands = [
      if (selected != null && !widget.brands.any((b) => sameText(b, selected))) selected,
      ...widget.brands,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _brandsOpen,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _brandsOpen = !_brandsOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    const Expanded(child: Text('Brands', style: TextStyle(fontWeight: FontWeight.w700))),
                    if (selected != null && !_brandsOpen) ...[
                      Flexible(child: Text(selected, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
                      const SizedBox(width: 8),
                    ],
                    ExcludeSemantics(child: Text(_brandsOpen ? '−' : '+', style: muted.copyWith(fontSize: 18))),
                  ],
                ),
              ),
            ),
          ),
          if (_brandsOpen) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text('Brands of the products loaded so far', style: muted.copyWith(fontSize: 12)),
            ),
            for (final brand in brands)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: _CheckRow(
                  label: brand,
                  selected: selected != null && sameText(selected, brand),
                  onTap: () => _pickBrand(selected != null && sameText(selected, brand) ? null : brand),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: color),
        ),
      );
}

/// One choice. Picking another replaces it, like the website's checkboxes.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
        value: selected,
        onChanged: (_) => onTap(),
        title: Text(label),
        dense: true,
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        activeColor: AppColors.brandYellow,
        checkColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      );
}
