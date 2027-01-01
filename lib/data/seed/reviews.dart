import '../../domain/domain.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';
import 'review_lines.dart';

/// Reviews for most treks, newest first. A few have none yet, because that is
/// what a new trek looks like.
List<Review> seedReviews(Moments when, List<Trek> treks, List<AppUser> users, List<TrekLog> logs) {
  const silent = {DemoAccounts.member, Cast.lucky, Cast.pankaj};
  final walkers = [
    for (final user in users)
      if (user.role == Role.member && !silent.contains(user.id)) user.id,
  ];
  // Dealt like cards. What has been said goes to the bottom of the deck, so
  // nobody reads the same sentence on one trek after another.
  final deck = Dice('reviews').some(reviewLines, reviewLines.length);
  final reviews = <Review>[];
  for (final (index, trek) in treks.indexed) {
    if (index % 8 == 7) continue;
    final dice = Dice('reviews ${trek.id}');
    final lines = deck
        .where((line) => line.fits(trek) && trek.suits(line.text))
        .take(dice.between(2, 4))
        .toList();
    final authors = dice.some(walkers, lines.length);
    for (final (nth, line) in lines.indexed) {
      deck
        ..remove(line)
        ..add(line);
      reviews.add(
        Review(
          id: 'rv-${trek.id}-${nth + 1}',
          trekId: trek.id,
          authorId: authors[nth],
          rating: line.stars,
          text: trek.fill(line.text),
          at: _after(trek, when, dice),
          isSample: true,
        ),
      );
    }
  }
  return reviews
    ..addAll(_ananyas(logs))
    ..sort((a, b) => b.at.compareTo(a.at));
}

/// Some days after they were there. Nobody has been on a closed trek lately.
DateTime _after(Trek trek, Moments when, Dice dice) {
  final latest = when.today.plusDays(-(dice.between(16, 330) + (trek.isClosed ? 660 : 0)));
  final day = trek.goodDayBefore(latest, dice).plusDays(dice.between(2, 14));
  return day.add(Duration(hours: dice.between(8, 22), minutes: dice.between(0, 59)));
}

Iterable<Review> _ananyas(List<TrekLog> logs) {
  final first = logs.where((log) => log.userId == DemoAccounts.member && log.finished).lastOrNull;
  return [
    if (first != null)
      Review(
        id: 'rv-ananya-1',
        trekId: first.trekId,
        authorId: DemoAccounts.member,
        rating: 5,
        text:
            'Took my brother, who hates walking. He has asked me twice when we '
            'are going again.',
        at: first.startedAt.add(const Duration(days: 9, hours: 12)),
        isSample: true,
      ),
  ];
}
