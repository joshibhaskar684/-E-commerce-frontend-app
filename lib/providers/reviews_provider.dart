import 'package:flutter/foundation.dart';

import '../data/sample_reviews.dart';
import '../models/review.dart';

/// Reviews shown on the reviews page.
///
/// Same behaviour as the website (components/Reviews/ReviewsComponent.jsx):
/// there is no reviews API yet, so the list starts with the sample reviews,
/// new reviews and helpful votes live in memory and reset when the app restarts.
class ReviewsProvider extends ChangeNotifier {
  final List<Review> _reviews = sampleReviews();

  /// reviewId → 'helpful' | 'unhelpful'
  final Map<String, String> _votes = {};

  /// Reviews of one product, or all reviews when [productId] is null.
  List<Review> forProduct(String? productId) =>
      productId == null ? List.unmodifiable(_reviews) : _reviews.where((r) => r.productId == productId).toList();

  /// Product name known from the sample reviews (used when the product
  /// itself could not be loaded).
  String? productNameFor(String productId) {
    for (final r in _reviews) {
      if (r.productId == productId) return r.productName;
    }
    return null;
  }

  String? voteOf(String reviewId) => _votes[reviewId];

  /// handleHelpful: a second tap on the same button removes the vote,
  /// switching sides moves it.
  void vote(String reviewId, {required bool helpful}) {
    final review = _reviews.firstWhere((r) => r.id == reviewId, orElse: () => throw StateError('No review'));
    final current = _votes[reviewId];
    final type = helpful ? 'helpful' : 'unhelpful';
    if (current == type) {
      if (helpful) {
        review.helpfulCount--;
      } else {
        review.unhelpfulCount--;
      }
      _votes.remove(reviewId);
    } else {
      if (current == 'helpful') review.helpfulCount--;
      if (current == 'unhelpful') review.unhelpfulCount--;
      if (helpful) {
        review.helpfulCount++;
      } else {
        review.unhelpfulCount++;
      }
      _votes[reviewId] = type;
    }
    notifyListeners();
  }

  /// handleSubmitReview — adds the review at the top of the list.
  Review add({
    required String productId,
    required String productName,
    required int rating,
    required String title,
    required String comment,
    required String userName,
    String? variant,
    List<String> photos = const [],
  }) {
    final review = Review(
      id: 'rev-${DateTime.now().millisecondsSinceEpoch}',
      productId: productId,
      productName: productName,
      userName: userName.trim(),
      userAvatar: null,
      verified: true,
      rating: rating,
      date: DateTime.now(),
      title: title.trim(),
      comment: comment.trim(),
      variant: (variant ?? '').trim().isEmpty ? 'Default Variant' : variant!.trim(),
      photos: photos,
      aspects: ReviewAspects(quality: rating, value: rating, shipping: 5),
    );
    _reviews.insert(0, review);
    notifyListeners();
    return review;
  }
}
