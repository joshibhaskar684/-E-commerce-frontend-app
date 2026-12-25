import 'package:intl/intl.dart';

/// A customer review (website: components/Reviews/ReviewsComponent.jsx).
///
/// The backend has no reviews API yet, so the website shows a built-in sample
/// set and keeps new reviews in memory. The app does exactly the same — see
/// [ReviewsProvider] and `lib/data/sample_reviews.dart`.
class Review {
  Review({
    required this.id,
    required this.productId,
    required this.productName,
    required this.userName,
    required this.userAvatar,
    required this.verified,
    required this.rating,
    required this.date,
    required this.title,
    required this.comment,
    this.variant,
    this.photos = const [],
    this.helpfulCount = 0,
    this.unhelpfulCount = 0,
    this.sellerResponse,
    this.aspects = const ReviewAspects(quality: 5, value: 5, shipping: 5),
  });

  final String id;
  final String productId;
  final String productName;
  final String userName;

  /// Photo URL, or null to show the user's initials.
  final String? userAvatar;
  final bool verified;
  final int rating;
  final DateTime date;
  final String title;
  final String comment;
  final String? variant;
  final List<String> photos;
  int helpfulCount;
  int unhelpfulCount;
  final SellerResponse? sellerResponse;
  final ReviewAspects aspects;

  /// "August 12, 2026" (website date format).
  String get dateLabel => formatReviewDate(date);
}

String formatReviewDate(DateTime d) => DateFormat('MMMM dd, yyyy').format(d);

class SellerResponse {
  const SellerResponse({required this.date, required this.comment});
  final DateTime date;
  final String comment;
}

class ReviewAspects {
  const ReviewAspects({required this.quality, required this.value, required this.shipping});
  final int quality;
  final int value;
  final int shipping;
}

/// Rating summary shown at the top of the reviews page.
class ReviewStats {
  const ReviewStats({
    required this.average,
    required this.total,
    required this.counts,
    required this.percents,
    required this.recommendPercent,
    required this.photosCount,
  });

  final double average;
  final int total;

  /// star (1-5) → number of reviews
  final Map<int, int> counts;

  /// star (1-5) → rounded percent of all reviews
  final Map<int, int> percents;

  /// Share of reviews with 4 or 5 stars.
  final int recommendPercent;
  final int photosCount;

  factory ReviewStats.of(List<Review> reviews) {
    final counts = {for (var s = 1; s <= 5; s++) s: 0};
    if (reviews.isEmpty) {
      return ReviewStats(
        average: 0,
        total: 0,
        counts: counts,
        percents: {for (var s = 1; s <= 5; s++) s: 0},
        recommendPercent: 0,
        photosCount: 0,
      );
    }
    var sum = 0;
    var photos = 0;
    for (final r in reviews) {
      sum += r.rating;
      counts[r.rating] = (counts[r.rating] ?? 0) + 1;
      photos += r.photos.length;
    }
    final total = reviews.length;
    return ReviewStats(
      average: double.parse((sum / total).toStringAsFixed(1)),
      total: total,
      counts: counts,
      percents: {for (var s = 1; s <= 5; s++) s: ((counts[s]! / total) * 100).round()},
      recommendPercent: ((reviews.where((r) => r.rating >= 4).length / total) * 100).round(),
      photosCount: photos,
    );
  }
}

/// Sort options of the reviews list.
enum ReviewSort {
  mostHelpful('Most Helpful'),
  newest('Newest First'),
  highest('Highest Rating'),
  lowest('Lowest Rating');

  const ReviewSort(this.label);
  final String label;
}
