import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'guard.dart';
import 'persisted_notifier.dart';
import 'treks.dart';
import 'users.dart';
import 'world.dart';

/// Newest first.
final reviewsProvider = NotifierProvider<ReviewsNotifier, List<Review>>(ReviewsNotifier.new);

final reviewsForProvider = Provider.family<List<Review>, String>(
  (ref, trekId) => [
    for (final review in ref.watch(reviewsProvider))
      if (review.trekId == trekId) review,
  ],
);

class ReviewsNotifier extends PersistedList<Review> with SeededState {
  @override
  String storeKey() => 'reviews';

  @override
  List<Review> pick(SeedWorld world) => world.reviews;

  @override
  Review readItem(Json json) => Review.fromJson(json);

  @override
  Json writeItem(Review item) => item.toJson();

  /// One review per person per trek: a second one replaces the first.
  Review add({required String trekId, required int rating, required String text}) {
    guard.require(Permission.reviewTreks);
    final me = this.me;
    if (rating < 1 || rating > 5) {
      throw const StoreRefusal(Refusal.invalid, 'Give one to five stars.');
    }
    final review = Review(
      id: ids.next('rv'),
      trekId: trekId,
      authorId: me.id,
      rating: rating,
      text: text.trim(),
      at: now,
    );
    final others = [
      for (final other in state)
        if (other.trekId != trekId || other.authorId != me.id) other,
    ];
    final isFirst = others.length == state.length;
    state = [review, ...others];
    peek(treksProvider.notifier).refreshRatings();
    if (isFirst) peek(usersProvider.notifier).award(me.id, Xp.review);
    return review;
  }
}
