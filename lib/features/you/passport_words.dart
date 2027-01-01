import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// The locked milestones someone is closest to, nearest first.
List<Milestone> nextMilestones(Passport passport, {int take = 3}) {
  final locked = [
    for (final milestone in passport.milestones)
      if (!milestone.unlocked) milestone,
  ];
  // A stable sort: milestones come in the order they are usually earned, and
  // ties should keep to that.
  final order = {for (final (i, milestone) in locked.indexed) milestone.id: i};
  locked.sort((a, b) {
    final closer = b.progress.compareTo(a.progress);
    return closer != 0 ? closer : order[a.id]!.compareTo(order[b.id]!);
  });
  return locked.take(take).toList();
}

/// What is still missing for a [milestone], in the unit it is measured in.
String gapTo(Milestone milestone, Passport passport, {bool feet = false}) {
  final totals = passport.totals;
  if (milestone.id.startsWith('alt-')) {
    final goal = int.parse(milestone.id.substring(4));
    return totals.highestM == 0
        ? milestone.detail
        : '${Format.altitude(goal - totals.highestM, feet: feet)} above your highest point';
  }
  if (milestone.id.startsWith('km-')) {
    final goal = int.parse(milestone.id.substring(3));
    return '${Format.km(((goal - totals.km) * 10).ceil() / 10)} to go';
  }
  int left(int of) => of - (milestone.progress * of).round();
  return switch (milestone.id) {
    'ten-nights' => '${Format.plural(left(10), 'more night')} in camp',
    'three-regions' => '${Format.plural(left(3), 'more region')} of India',
    'six-regions' => '${Format.plural(left(6), 'more region')} of India',
    'six-ritus' => '${Format.plural(left(6), 'more season')} to walk in',
    'fort-keeper' => '${Format.plural(left(3), 'more fort')} to reach',
    'three-lakes' => '${Format.plural(left(3), 'more trek')} to a lake',
    'sharp-eyes' =>
      '${Format.plural(left(10), 'more bird, animal or flower', 'more birds, animals or flowers')} to spot',
    _ => milestone.detail,
  };
}

/// The name of a milestone with its height in the unit this person reads.
String titleOf(Milestone milestone, {bool feet = false}) => feet && milestone.id.startsWith('alt-')
    ? '${Format.altitude(int.parse(milestone.id.substring(4)), feet: true)} stone'
    : milestone.title;

/// What it takes, with its height in the unit this person reads.
String detailOf(Milestone milestone, {bool feet = false}) => feet && milestone.id.startsWith('alt-')
    ? 'Stand at ${Format.altitude(int.parse(milestone.id.substring(4)), feet: true)} or higher'
    : milestone.detail;

/// A few words for under a stone: when it was reached, or what is missing.
String captionOf(Milestone milestone, Passport passport, {bool feet = false}) {
  if (milestone.unlockedAt case final at?) return Format.date(at);
  final id = milestone.id;
  if (id.startsWith('alt-') && passport.totals.highestM > 0) {
    final gap = int.parse(id.substring(4)) - passport.totals.highestM;
    return '${Format.altitude(gap, feet: feet)} to go';
  }
  if (id.startsWith('km-')) return gapTo(milestone, passport);
  final goal = targetOf(milestone);
  return goal <= 1 ? 'Not yet' : '${(milestone.progress * goal).round()} of $goal';
}

/// How many of something a milestone asks for. 1 when it is a single feat.
int targetOf(Milestone milestone) => switch (milestone.id) {
  'ten-nights' || 'sharp-eyes' => 10,
  'six-regions' || 'six-ritus' => 6,
  'three-regions' || 'fort-keeper' || 'three-lakes' => 3,
  _ => 1,
};
