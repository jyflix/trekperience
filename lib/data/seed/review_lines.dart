import '../../domain/domain.dart';
import 'places.dart';

typedef ReviewLine = ({int stars, String text, bool Function(Trek trek) fits});

bool _any(Trek trek) => true;
bool _camps(Trek trek) => trek.days >= 2;
bool _gentle(Trek trek) => trek.difficulty.index <= Difficulty.moderate.index;
bool _serious(Trek trek) => trek.difficulty != Difficulty.easy;
bool _wetHills(Trek trek) =>
    trek.region == TrekRegion.westernGhats || trek.region == TrekRegion.northeast;

/// What people say about treks, with the kind of trek each is true of.
/// Placeholders like {camp} are filled in from the trek.
final List<ReviewLine> reviewLines = [
  // Anywhere
  (stars: 4, text: 'Beautiful, but busy on the weekend. Go midweek if you can.', fits: _any),
  (
    stars: 5,
    text:
        'Our leader stopped the group when the cloud came in, and it cleared in '
        'an hour. I trust people like that.',
    fits: _any,
  ),
  (stars: 3, text: 'Good trail, poor toilets. Carry a trowel and do it properly.', fits: _any),
  (
    stars: 5,
    text: 'I came for photographs and went home with three friends and no photographs.',
    fits: _any,
  ),
  (stars: 4, text: 'Nobody rushed me. That alone is worth four stars.', fits: _any),
  (stars: 4, text: 'Start early. The light before eight is worth losing sleep over.', fits: _any),
  (
    stars: 3,
    text: 'The walk is lovely. The plastic people leave behind is not. Bring a bag.',
    fits: _any,
  ),
  (
    stars: 5,
    text:
        'My father walked this in 1989 and drew me a map from memory. He had '
        'even the tea stall right.',
    fits: _any,
  ),
  (
    stars: 4,
    text: 'Well marked almost everywhere. Keep the group together at the last fork.',
    fits: _any,
  ),
  (stars: 4, text: 'Two litres of water was not enough for me. Carry three.', fits: _any),
  (
    stars: 5,
    text: 'Went with my sister, who had never trekked. She has already booked the next one.',
    fits: _gentle,
  ),
  (stars: 5, text: 'Did it at 52 with a bad knee and good company. Slow is fine.', fits: _gentle),

  // The top
  (
    stars: 4,
    text: 'The last stretch to {high} is steeper than it sounds on paper. Train on stairs.',
    fits: _any,
  ),
  (
    stars: 5,
    text: 'Reached {high} with nobody else around. Complete silence for five whole minutes.',
    fits: _any,
  ),
  (
    stars: 3,
    text: 'Could not see a thing from {high} because of the cloud. Still glad I went.',
    fits: _any,
  ),
  (
    stars: 5,
    text: 'I proposed at {high}. She said yes, and then asked for her gloves back.',
    fits: (trek) => trek.nightTempC <= 5,
  ),
  (
    stars: 4,
    text: 'Everyone tells you about {high}. Nobody tells you about your knees the day after.',
    fits: _serious,
  ),

  // Nights out
  (stars: 5, text: 'The evening at {camp} alone was worth the bus ride.', fits: _camps),
  (
    stars: 4,
    text:
        'The road to {base} took longer than the longest day of walking. Keep a '
        'spare day.',
    fits: (trek) => trek.days >= 4,
  ),
  (
    stars: 5,
    text: 'Hot soup was waiting at {camp} when we limped in. I think about that soup often.',
    fits: _camps,
  ),
  (
    stars: 5,
    text: 'No network for {nights} nights. I had forgotten what that feels like.',
    fits: (trek) => trek.days >= 3,
  ),
  (
    stars: 4,
    text: 'Rajma rice and second helpings every night. I came home heavier.',
    fits: (trek) => trek.region.isHimalayan && trek.days >= 3,
  ),
  (stars: 4, text: 'A tent for two means two small people. We are not small people.', fits: _camps),
  (
    stars: 5,
    text: 'I had never seen that many stars. Somebody had to tell me to go to bed.',
    fits: _camps,
  ),
  (
    stars: 5,
    text: 'The cook made jalebi at {top}. I do not know how and I will not ask.',
    fits: (trek) => trek.region.isHimalayan && trek.days >= 4,
  ),
  (
    stars: 4,
    text: 'Colder than I packed for. Believe the packing list, the gloves above all.',
    fits: (trek) => trek.nightTempC <= 0,
  ),
  (
    stars: 5,
    text: 'Woke up with ice on the inside of the tent. Would do it again tomorrow.',
    fits: (trek) => trek.nightTempC <= -3 && trek.days >= 2,
  ),

  // Hard work
  (
    stars: 4,
    text: 'Hard on the knees coming down. Poles helped more than I expected.',
    fits: (trek) => trek.ascentM > 500,
  ),
  (
    stars: 4,
    text:
        'Starts gently from {base} and then stops being gentle. Eat a proper '
        'breakfast.',
    fits: _serious,
  ),
  (stars: 3, text: 'Sold to me as easy. It is not. It is very good, though.', fits: _serious),
  (
    stars: 5,
    text: 'The fourth day broke me and the fifth day fixed me.',
    fits: (trek) => trek.days >= 5,
  ),
  (stars: 5, text: 'Trained for two months and was grateful for every stair.', fits: _serious),

  // Kinds of places
  (
    stars: 5,
    text:
        'Cold buttermilk at the top, sold by a lady who climbs up every single '
        'day. Respect.',
    fits: (trek) => trek.has(WaypointKind.fort),
  ),
  (
    stars: 4,
    text: 'Go just after the rains. Green everywhere, and the steps are dry.',
    fits: (trek) => trek.has(WaypointKind.fort),
  ),
  (
    stars: 5,
    text: 'We got to the lake at four, and for a while nobody wanted to talk.',
    fits: (trek) => trek.has(WaypointKind.lake),
  ),
  (
    stars: 5,
    text: 'Two different worlds on the two sides of the pass. Save your lunch for the top.',
    fits: (trek) => trek.name.contains('Pass'),
  ),
  (
    stars: 5,
    text: 'Lay down in the grass for an hour. That was the whole plan, and it was a good plan.',
    fits: (trek) => trek.has(WaypointKind.meadow),
  ),
  (
    stars: 5,
    text: 'Shoes off for the sand, shoes on for the rocks, all day long.',
    fits: (trek) => trek.has(WaypointKind.beach),
  ),
  (
    stars: 5,
    text:
        'Shoes off at the temple, a few quiet minutes, shoes on again. That was the '
        'best stop of the day.',
    fits: (trek) => trek.waypoints.any(
      (stop) => RegExp('temple|shrine', caseSensitive: false).hasMatch(stop.name),
    ),
  ),

  // Regions
  (
    stars: 4,
    text: 'Local train, shared jeep, hill, bhaji, home by nine. A perfect Sunday.',
    fits: (trek) => trek.region == TrekRegion.sahyadri,
  ),
  (stars: 4, text: 'Leeches in the wet months. Harmless. I screamed anyway.', fits: _wetHills),
  (
    stars: 5,
    text: 'The family we stayed with would not let us wash a single plate.',
    fits: (trek) => trek.region == TrekRegion.northeast && trek.days >= 2,
  ),
  (
    stars: 4,
    text: 'Two days in Leh before you start is not optional. I took one and paid for it.',
    fits: (trek) => trek.region == TrekRegion.ladakh,
  ),
  (
    stars: 5,
    text: 'Kanchenjunga turned pink at five in the morning and the whole hut went quiet.',
    fits: (trek) => trek.region == TrekRegion.sikkimDarjeeling,
  ),
  (
    stars: 4,
    text: 'Sunrise from the top of Rajasthan, with a chai stall waiting at the bottom.',
    fits: (trek) => trek.region == TrekRegion.aravalli,
  ),
  (
    stars: 5,
    text: 'Forest all the way up, sea in every direction at the top.',
    fits: (trek) => trek.region == TrekRegion.islands,
  ),
];
