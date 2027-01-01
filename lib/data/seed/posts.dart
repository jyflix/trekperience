import '../../domain/domain.dart';
import '../../domain/wording.dart';
import 'batches.dart';
import 'dice.dart';
import 'moments.dart';
import 'people.dart';
import 'places.dart';
import 'post_lines.dart';

/// The campfire. Newest first. [treks] are the ones people can go on.
List<Post> seedPosts(Moments when, SeedBatches batches, List<Trek> treks) {
  final crowd = Dice('shabash');
  return [
    for (final line in everydayPosts) _post(when, line, null, crowd),
    ..._seasonal(when, treks, crowd),
    ..._buddies(when, batches, {for (final trek in treks) trek.id: trek}),
    ..._trouble(when),
  ]..sort((a, b) => b.at.compareTo(a.at));
}

Post _post(Moments when, PostLine line, Trek? trek, Dice crowd) {
  final at = when.ago(hours: line.hoursAgo, minutes: crowd.between(3, 50));
  final isStory = line.kind == PostKind.story;
  return Post(
    id: line.id,
    kind: line.kind,
    authorId: line.by,
    trekId: trek?.id,
    text: trek == null ? line.text : trek.fill(line.text),
    at: at,
    baseShabash: isStory ? crowd.between(18, 140) : crowd.between(2, 20),
    shabash: crowd.some(_readers.where((id) => id != line.by), crowd.between(2, 7)).toSet(),
    scene: trek?.scene.copyWith(hour: crowd.pick(const [6.2, 9.5, 17.6, 20])),
    comments: [
      for (final (index, (authorId, text)) in line.replies.indexed)
        Comment(
          id: '${line.id}-c${index + 1}',
          authorId: authorId,
          text: text,
          // Spread between the post and now, in order.
          at: at.add(when.now.difference(at) * ((index + 1) / (line.replies.length + 2))),
        ),
    ],
  );
}

const _readers = [
  Cast.aditya,
  Cast.anita,
  Cast.arnab,
  Cast.divya,
  Cast.fatima,
  Cast.imran,
  Cast.joel,
  Cast.meenakshi,
  Cast.prachi,
  Cast.ritika,
  Cast.siddharth,
  Cast.sneha,
  Cast.zara,
  DemoAccounts.member,
  DemoAccounts.leader,
];

/// Puts each seasonal line on a trek it fits, and drops it when none does.
List<Post> _seasonal(Moments when, List<Trek> treks, Dice crowd) {
  final used = <String>{};
  final posts = <Post>[];
  for (final (line, fits) in seasonalPosts) {
    final month = when.ago(hours: line.hoursAgo).month;
    final places = [
      for (final trek in treks)
        if (trek.isBeingWalked &&
            trek.isInSeason(month) &&
            !used.contains(trek.id) &&
            fits(trek, month) &&
            trek.suits(line.text))
          trek,
    ];
    if (places.isEmpty) continue;
    final trek = Dice(line.id).pick(places);
    used.add(trek.id);
    posts.add(_post(when, line, trek, crowd));
  }
  return posts;
}

/// Lifts to batches that are really leaving: the one Ananya is on, and the next
/// ones in three other parts of the country.
List<Post> _buddies(Moments when, SeedBatches batches, Map<String, Trek> treks) {
  final leaving = [(batches.next, treks[batches.next.trekId]!)];
  for (final batch in batches.ahead) {
    final trek = treks[batch.trekId]!;
    if (leaving.length == 4) break;
    if (trek.isBeingWalked && leaving.every((other) => other.$2.region != trek.region)) {
      leaving.add((batch, trek));
    }
  }
  return [for (final (index, (batch, trek)) in leaving.indexed) _buddy(when, index, batch, trek)];
}

Post _buddy(Moments when, int index, Batch batch, Trek trek) {
  final dice = Dice('buddy ${batch.id}');
  final (city, mode, local) = _roads[trek.region]!;
  final isOvernight = mode != 'Shared cab';
  final ride = switch (mode) {
    'Train' => 'Overnight train, then a shared jeep',
    'Bus' => 'Evening bus, then a shared jeep',
    _ => 'One big cab',
  };
  final id = 'po-buddy-${index + 1}';
  return Post(
    id: id,
    kind: PostKind.buddy,
    // Imran and Rahul have seats on the batch Ananya is joining.
    authorId: index == 0 ? Cast.imran : local,
    trekId: trek.id,
    text: trek.fill(
      'Going from $city for the {trek} batch on ${shortDate(batch.start)}. '
      '$ride to {base}, split evenly.',
    ),
    at: when.ago(hours: 26 + 41 * index, minutes: dice.between(1, 50)),
    baseShabash: dice.between(1, 9),
    buddy: BuddyPlan(
      fromCity: city,
      date: batch.start.plusDays(isOvernight || trek.days > 2 ? -1 : 0),
      seats: dice.between(2, 4),
      mode: mode,
      joined: index.isOdd ? const {Cast.anita} : const {},
    ),
    comments: [
      if (index == 0)
        Comment(
          id: '$id-c1',
          authorId: Cast.rahul,
          text: 'On the same batch. Will confirm tonight.',
          at: when.ago(hours: 19),
        ),
    ],
  );
}

/// How people usually get near a region, and someone who would offer a lift.
const _roads = {
  TrekRegion.garhwal: ('Delhi', 'Train', Cast.zara),
  TrekRegion.kumaon: ('Delhi', 'Train', Cast.siddharth),
  TrekRegion.himachal: ('Chandigarh', 'Bus', Cast.ritika),
  TrekRegion.kashmir: ('Srinagar', 'Shared cab', Cast.fatima),
  TrekRegion.ladakh: ('Leh', 'Shared cab', Cast.tsering),
  TrekRegion.sikkimDarjeeling: ('Siliguri', 'Shared cab', Cast.prabin),
  TrekRegion.northeast: ('Guwahati', 'Shared cab', Cast.arnab),
  TrekRegion.sahyadri: ('Pune', 'Shared cab', Cast.omkar),
  TrekRegion.westernGhats: ('Bengaluru', 'Bus', Cast.divya),
  TrekRegion.aravalli: ('Jaipur', 'Shared cab', Cast.yash),
  TrekRegion.islands: ('Sri Vijaya Puram', 'Shared cab', Cast.meenakshi),
};

/// Work for the moderator: one clear case, one that needs thought, and one that
/// has already been taken down.
List<Post> _trouble(Moments when) => [
  Post(
    id: reportedPostId,
    kind: PostKind.story,
    authorId: Cast.lucky,
    text:
        'Forest permits without the queue, no ID needed, any trek, cheapest '
        'rate. Message me.',
    at: when.ago(hours: 28),
    reports: const {
      Cast.ritika: 'Selling fake permits',
      Cast.vikram: 'Scam',
      Cast.bikram: 'People get turned back at the check post with these',
    },
  ),
  Post(
    id: 'po-shortcut',
    kind: PostKind.question,
    authorId: Cast.manav,
    text:
        'Is there a way around the check post if you reach after six? Asking '
        'for a friend who is always late.',
    at: when.ago(hours: 40),
    baseShabash: 3,
    comments: [
      Comment(
        id: 'po-shortcut-c1',
        authorId: Cast.bikram,
        text: 'No. Sleep in the village and go in the morning.',
        at: when.ago(hours: 36),
      ),
    ],
    reports: const {Cast.zara: 'Encourages breaking park rules'},
  ),
  Post(
    id: 'po-tents',
    kind: PostKind.story,
    authorId: Cast.pankaj,
    text: 'SELLING 12 USED TENTS!!! CHEAP CHEAP CHEAP!!! CALL NOW!!!',
    at: when.ago(days: 12, hours: 4),
    reports: const {Cast.sneha: 'Spam', Cast.yash: 'Spam'},
    takedown: Takedown(
      reason: 'Selling something, or a scam',
      byId: DemoAccounts.admin,
      at: when.at(9, 10, 12),
    ),
  ),
];
