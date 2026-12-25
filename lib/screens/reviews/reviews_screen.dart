import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/review.dart';
import '../../providers/auth_provider.dart';
import '../../providers/reviews_provider.dart';
import '../../widgets/net_image.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/state_views.dart';
import '../routes.dart';

/// Customer reviews (website: components/Reviews/ReviewsComponent.jsx,
/// route /reviews?productId=…&write=true).
///
/// Like the website, it starts from built-in sample reviews; new reviews and
/// helpful votes are kept in memory until the app is closed.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, this.productId, this.productName, this.openWriter = false});

  /// Show only this product's reviews (null = all reviews).
  final String? productId;
  final String? productName;

  /// Open the "Write a Review" form straight away ("Rate product").
  final bool openWriter;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  late String? _productId = widget.productId;
  final _search = TextEditingController();
  String _query = '';
  int? _star; // null = all stars
  bool _onlyPhotos = false;
  bool _onlyVerified = false;
  ReviewSort _sort = ReviewSort.mostHelpful;

  @override
  void initState() {
    super.initState();
    if (widget.openWriter) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openWriter();
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String? get _productName {
    if (_productId == null) return null;
    if (_productId == widget.productId && (widget.productName ?? '').isNotEmpty) return widget.productName;
    return context.read<ReviewsProvider>().productNameFor(_productId!);
  }

  bool get _hasFilters => _star != null || _onlyPhotos || _onlyVerified || _query.trim().isNotEmpty;

  void _resetFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _star = null;
      _onlyPhotos = false;
      _onlyVerified = false;
    });
  }

  List<Review> _filtered(List<Review> all) {
    final q = _query.trim().toLowerCase();
    final list = all.where((r) {
      if (_star != null && r.rating != _star) return false;
      if (_onlyPhotos && r.photos.isEmpty) return false;
      if (_onlyVerified && !r.verified) return false;
      if (q.isNotEmpty &&
          !r.title.toLowerCase().contains(q) &&
          !r.comment.toLowerCase().contains(q) &&
          !r.userName.toLowerCase().contains(q) &&
          !r.productName.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
    list.sort((a, b) => switch (_sort) {
          ReviewSort.mostHelpful => b.helpfulCount.compareTo(a.helpfulCount),
          ReviewSort.newest => b.date.compareTo(a.date),
          ReviewSort.highest => b.rating.compareTo(a.rating),
          ReviewSort.lowest => a.rating.compareTo(b.rating),
        });
    return list;
  }

  Future<void> _openWriter() async {
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _WriteReviewSheet(
        productId: _productId ?? '1',
        productName: _productName ?? 'General E-Commerce Purchase',
      ),
    );
    if (submitted == true && mounted) {
      showAppSnack(context, 'Thank you! Your review has been submitted successfully.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReviewsProvider>();
    final relevant = provider.forProduct(_productId);
    final stats = ReviewStats.of(relevant);
    final reviews = _filtered(relevant);
    final photos = [for (final r in relevant) for (final p in r.photos) (p, r)];
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final productName = _productName;

    return Scaffold(
      appBar: AppBar(title: Text(_productId == null ? 'Customer Reviews' : 'Reviews')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openWriter,
        icon: const Icon(Icons.rate_review_outlined),
        label: const Text('Write a Review'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // ── Header ──
          if (_productId != null && widget.productId != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => setState(() => _productId = null),
                icon: const Icon(Icons.arrow_back_rounded, size: 14),
                label: const Text('ALL REVIEWS', style: TextStyle(fontSize: 12, letterSpacing: 0.6)),
              ),
            )
          else
            Text('VERIFIED CUSTOMER RATINGS',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w700,
                  color: Tone.blue.foreground(context),
                )),
          const SizedBox(height: 4),
          Text(
            productName != null ? '$productName - Reviews' : 'Customer Reviews & Ratings',
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text('Real feedback from verified buyers across India.',
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          if (_productId != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => AppRoutes.openProduct(context, _productId!),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('View Product'),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // ── Rating summary ──
          _RatingSummary(
            stats: stats,
            selectedStar: _star,
            onStarTap: (s) => setState(() => _star = _star == s ? null : s),
          ),
          const SizedBox(height: 14),
          const _AspectSatisfaction(),

          // ── Customer photos ──
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 14),
            SectionCard(
              title: 'Customer Photos & Videos (${photos.length})',
              icon: Icons.photo_camera_outlined,
              trailing: Text('Tap to inspect', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              child: SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => _PhotoThumb(
                    url: photos[i].$1,
                    size: 92,
                    onTap: () => _showLightbox(context, photos[i].$1, photos[i].$2),
                  ),
                ),
              ),
            ),
          ],

          // ── Controls ──
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search reviews...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        label: const Text('With Photos'),
                        selected: _onlyPhotos,
                        onSelected: (v) => setState(() => _onlyPhotos = v),
                      ),
                      FilterChip(
                        label: const Text('Verified Buyers'),
                        selected: _onlyVerified,
                        onSelected: (v) => setState(() => _onlyVerified = v),
                      ),
                      PopupMenuButton<ReviewSort>(
                        initialValue: _sort,
                        tooltip: 'Sort reviews',
                        onSelected: (v) => setState(() => _sort = v),
                        itemBuilder: (_) => [
                          for (final s in ReviewSort.values) PopupMenuItem(value: s, child: Text(s.label)),
                        ],
                        child: Chip(
                          avatar: const Icon(Icons.sort_rounded, size: 18),
                          label: Text(_sort.label),
                        ),
                      ),
                    ],
                  ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text('RATING:',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: scheme.onSurfaceVariant,
                            )),
                        const SizedBox(width: 8),
                        for (final s in <int?>[null, 5, 4, 3, 2, 1]) ...[
                          ChoiceChip(
                            showCheckmark: false,
                            label: Text(s == null ? 'All Stars' : '$s ★'),
                            selected: _star == s,
                            selectedColor: Tone.blue.foreground(context),
                            labelStyle: TextStyle(
                              color: _star == s ? Theme.of(context).colorScheme.surface : null,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) => setState(() => _star = s),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── List ──
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'SHOWING ${reviews.length} ${reviews.length == 1 ? 'REVIEW' : 'REVIEWS'}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (_hasFilters) TextButton(onPressed: _resetFilters, child: const Text('Reset Filters')),
            ],
          ),
          const SizedBox(height: 6),
          if (reviews.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  children: [
                    Icon(Icons.reviews_outlined, size: 44, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text('No reviews match your filters',
                        textAlign: TextAlign.center, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      'Try clearing your search query or selecting a different star rating filter.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _resetFilters, child: const Text('Clear All Filters')),
                  ],
                ),
              ),
            )
          else
            for (final r in reviews)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ReviewCard(
                  review: r,
                  vote: provider.voteOf(r.id),
                  onVote: (helpful) => provider.vote(r.id, helpful: helpful),
                  onPhotoTap: (url) => _showLightbox(context, url, r),
                ),
              ),
        ],
      ),
    );
  }
}

void _showLightbox(BuildContext context, String url, Review review) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Container(
                color: Colors.black,
                height: 340,
                child: InteractiveViewer(child: NetImage(url, fit: BoxFit.contain)),
              ),
              Positioned(
                right: 6,
                top: 6,
                child: IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Avatar(review: review, radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(review.userName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(review.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    StarRating(rating: review.rating.toDouble(), size: 16),
                  ],
                ),
                const SizedBox(height: 10),
                Text(review.comment, maxLines: 4, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.stats, required this.selectedStar, required this.onStarTap});

  final ReviewStats stats;
  final int? selectedStar;
  final ValueChanged<int> onStarTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final green = Tone.green.foreground(context);
    final avgText = stats.total == 0 ? '0' : stats.average.toStringAsFixed(1);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: avgText, style: t.displaySmall?.copyWith(fontWeight: FontWeight.w900)),
              TextSpan(text: '/5', style: t.titleLarge?.copyWith(color: scheme.onSurfaceVariant)),
            ])),
            const SizedBox(height: 4),
            StarRating(rating: stats.average.roundToDouble(), size: 24),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
                children: [
                  const TextSpan(text: 'Based on '),
                  TextSpan(text: '${stats.total}', style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w800)),
                  const TextSpan(text: ' verified ratings'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: Tone.green.background(context), borderRadius: BorderRadius.circular(100)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_rounded, size: 15, color: green),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('${stats.recommendPercent}% of customers recommend this item',
                        style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 12.5)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final star in const [5, 4, 3, 2, 1])
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onStarTap(star),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: selectedStar == star ? Tone.blue.background(context) : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34,
                        child: Row(
                          children: [
                            Text('$star', style: const TextStyle(fontWeight: FontWeight.w600)),
                            const Icon(Icons.star_rounded, size: 14, color: starColor),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(100),
                          child: LinearProgressIndicator(
                            value: (stats.percents[star] ?? 0) / 100,
                            minHeight: 10,
                            backgroundColor: scheme.surfaceContainerHigh,
                            color: star >= 4
                                ? const Color(0xFF10B981)
                                : star == 3
                                    ? const Color(0xFFFBBF24)
                                    : const Color(0xFFF43F5E),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 64,
                        child: Text(
                          '${stats.counts[star] ?? 0} (${stats.percents[star] ?? 0}%)',
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Static block on the website as well.
class _AspectSatisfaction extends StatelessWidget {
  const _AspectSatisfaction();

  static const _aspects = [
    ('Product Quality', '4.8 / 5', 0.96),
    ('Value for Money', '4.6 / 5', 0.92),
    ('Delivery & Packaging', '4.9 / 5', 0.98),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blue = Tone.blue.foreground(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ASPECT SATISFACTION',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: scheme.onSurfaceVariant,
                )),
            const SizedBox(height: 10),
            for (final (label, score, value) in _aspects) ...[
              Row(
                children: [
                  Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                  Text(score, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: blue)),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  color: blue,
                  backgroundColor: scheme.surfaceContainerHigh,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.review, this.radius = 20});

  final Review review;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = review.userAvatar;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.secondaryContainer,
      child: url == null
          ? Text(initialsOf(review.userName),
              style: TextStyle(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w700))
          : ClipOval(child: NetImage(url, width: radius * 2, height: radius * 2, fallbackIcon: Icons.person_rounded)),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.url, required this.onTap, this.size = 76});

  final String url;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(width: size, height: size, child: NetImage(url)),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, required this.vote, required this.onVote, required this.onPhotoTap});

  final Review review;
  final String? vote;
  final ValueChanged<bool> onVote;
  final ValueChanged<String> onPhotoTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final r = review;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Avatar(review: r),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(r.userName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (r.verified)
                            const TonePill(
                              label: 'Verified Buyer',
                              icon: Icons.check_circle_rounded,
                              tone: Tone.green,
                              small: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text('Reviewed on ${r.dateLabel}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StarRating(rating: r.rating.toDouble(), size: 15),
                    Text('${r.rating}.0', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(r.title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            if ((r.variant ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              TonePill(label: r.variant!, small: true),
            ],
            const SizedBox(height: 8),
            Text(r.comment, style: t.bodyMedium?.copyWith(height: 1.45)),
            if (r.photos.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final p in r.photos) _PhotoThumb(url: p, onTap: () => onPhotoTap(p))],
              ),
            ],
            if (r.sellerResponse != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Tone.blue.background(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border(left: BorderSide(color: Tone.blue.foreground(context), width: 3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.storefront_outlined, size: 15, color: Tone.blue.foreground(context)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Official Seller Response • ${formatReviewDate(r.sellerResponse!.date)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Tone.blue.foreground(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(r.sellerResponse!.comment, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
            ],
            const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Was this review helpful?', style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                _VoteButton(
                  icon: Icons.thumb_up_alt_outlined,
                  label: 'Helpful (${r.helpfulCount})',
                  active: vote == 'helpful',
                  tone: Tone.blue,
                  onTap: () => onVote(true),
                ),
                _VoteButton(
                  icon: Icons.thumb_down_alt_outlined,
                  label: '(${r.unhelpfulCount})',
                  active: vote == 'unhelpful',
                  tone: Tone.red,
                  onTap: () => onVote(false),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({required this.icon, required this.label, required this.active, required this.tone, required this.onTap});

  final IconData icon;
  final String label;
  final bool active;
  final Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? tone.foreground(context) : null;
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: fg,
        backgroundColor: active ? tone.background(context) : null,
        side: BorderSide(color: active ? tone.foreground(context) : scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 16),
      label: Text(label),
    );
  }
}

/// "Write a Review" form (website modal).
class _WriteReviewSheet extends StatefulWidget {
  const _WriteReviewSheet({required this.productId, required this.productName});

  final String productId;
  final String productName;

  @override
  State<_WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends State<_WriteReviewSheet> {
  int _rating = 5;
  final _title = TextEditingController();
  final _comment = TextEditingController();
  late final _name = TextEditingController(text: context.read<AuthProvider>().name ?? '');
  late final _email = TextEditingController(text: context.read<AuthProvider>().profile?.email ?? '');
  final _photos = TextEditingController();

  @override
  void dispose() {
    for (final c in [_title, _comment, _name, _email, _photos]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _ratingLabel => switch (_rating) {
        5 => 'Excellent! 🌟',
        4 => 'Good 👍',
        3 => 'Average 😐',
        _ => 'Poor 👎',
      };

  void _submit() {
    if (_title.text.trim().isEmpty || _comment.text.trim().isEmpty || _name.text.trim().isEmpty) {
      showAppSnack(context, 'Please fill out all required fields.');
      return;
    }
    final photos = _photos.text
        .split(',')
        .map((u) => u.trim())
        .where((u) => u.startsWith('http://') || u.startsWith('https://'))
        .toList();
    context.read<ReviewsProvider>().add(
          productId: widget.productId,
          productName: widget.productName,
          rating: _rating,
          title: _title.text,
          comment: _comment.text,
          userName: _name.text,
          photos: photos,
        );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Write a Review', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text('Share your experience with the community',
                  style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              Text('Overall Rating', style: t.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Row(
                children: [
                  StarPicker(value: _rating, onChanged: (v) => setState(() => _rating = v)),
                  const SizedBox(width: 10),
                  Flexible(child: Text(_ratingLabel, style: const TextStyle(fontWeight: FontWeight.w700))),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Review Headline / Title *',
                  hintText: 'e.g. Incredible camera & lightning fast delivery!',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _comment,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Detailed Feedback *',
                  alignLabelWithHint: true,
                  hintText: 'What did you like or dislike? How was the build quality, performance, or packaging?',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Your Name *', hintText: 'e.g. Rahul Sharma'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address', hintText: 'e.g. rahul@example.com'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _photos,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Add Photo URLs (comma separated)',
                  hintText: 'https://example.com/photo1.jpg, https://example.com/photo2.jpg',
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(onPressed: _submit, child: const Text('Submit Review'))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
