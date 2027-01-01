import '../../core/scenery/scene_spec.dart';
import '../../domain/domain.dart';
import 'people.dart';

/// What people wrote at the campfire. Placeholders like {camp} are filled in
/// from the trek a line lands on.
typedef PostLine = ({
  String id,
  PostKind kind,
  String by,
  int hoursAgo,
  String text,
  List<(String by, String text)> replies,
});

/// Ananya's own, the one her notices point to.
const ananyasPostId = 'po-packing';

/// Reported, and waiting for Kabir.
const reportedPostId = 'po-permits';

/// Posts that read well on any day of the year.
const List<PostLine> everydayPosts = [
  (
    id: ananyasPostId,
    kind: PostKind.story,
    by: DemoAccounts.member,
    hoursAgo: 9,
    text:
        'Things I carried and never used: a second pair of jeans, a hair '
        'dryer, a novel. Things I borrowed: sunscreen, every single day.',
    replies: [
      (Cast.prachi, 'The hair dryer. I need the full story.'),
      (Cast.zara, 'I once carried an iron. We do not speak of it.'),
      (Cast.bikram, 'Next time read the list. I wrote half of it for people like you two.'),
    ],
  ),
  (
    id: 'po-solo',
    kind: PostKind.question,
    by: Cast.prachi,
    hoursAgo: 20,
    text:
        'Going alone, joining a batch where I know nobody. Has anyone done '
        'this? How were the tents shared?',
    replies: [
      (
        DemoAccounts.member,
        'Did it twice. Ask the organiser for the tent plan before you pay. '
            'Mine had put the women together without being asked.',
      ),
      (
        Cast.sayali,
        'I lead many batches like this. If anything feels off, tell your '
            'leader on day one. That is our job.',
      ),
    ],
  ),
  (
    id: 'po-silence',
    kind: PostKind.story,
    by: Cast.imran,
    hoursAgo: 31,
    text:
        'Our leader made us stand still for five minutes at the top with our '
        'phones in our pockets. I have thought about those five minutes every '
        'day since.',
    replies: [(Cast.divya, 'More leaders should do this.')],
  ),
  (
    id: 'po-jacket',
    kind: PostKind.question,
    by: Cast.meenakshi,
    hoursAgo: 44,
    text:
        'First trek in two weeks and I have never owned anything warmer than a '
        'hoodie. Rent or buy?',
    replies: [
      (
        Cast.sneha,
        'Rent the jacket, buy the shoes. Shoes need breaking in, jackets do '
            'not.',
      ),
      (DemoAccounts.member, 'Rent. I bought mine only after the third trek.'),
    ],
  ),
  (
    id: 'po-mother',
    kind: PostKind.story,
    by: Cast.anita,
    hoursAgo: 58,
    text:
        'My mother came along for the first time. She is 58, walked slower '
        'than everyone, and was the only one with dry socks on the last day.',
    replies: [
      (Cast.fatima, 'Please adopt me.'),
      (Cast.ritika, 'Mine is 61 and wants to know which shoes she wore.'),
    ],
  ),
  (
    id: 'po-wrappers',
    kind: PostKind.story,
    by: Cast.ritika,
    hoursAgo: 82,
    text:
        'Picked up three kilos of wrappers between two camps. If you carried '
        'it up full, it weighs less going down.',
    replies: [(DemoAccounts.organiser, 'We hand out a bag on day one now. It works.')],
  ),
  (
    id: 'po-knees',
    kind: PostKind.question,
    by: Cast.rahul,
    hoursAgo: 101,
    text:
        'My knees hurt only on the way down. Poles, knee caps or shorter '
        'steps?',
    replies: [
      (
        Cast.bikram,
        'Poles, and shorter steps always. Then strengthen your thighs: chair '
            'squats, three rounds a day.',
      ),
    ],
  ),
  (
    id: 'po-hail',
    kind: PostKind.story,
    by: Cast.lalrin,
    hoursAgo: 120,
    text:
        'It hailed for two hours, so we played antakshari through the tent '
        'walls. The tent next door won and has not stopped talking about it.',
    replies: [],
  ),
  (
    id: 'po-flat-city',
    kind: PostKind.question,
    by: Cast.yash,
    hoursAgo: 139,
    text:
        'How do you train in a flat city? The nearest hill to me is a '
        'flyover.',
    replies: [
      (
        Cast.vikram,
        'Stairs with a six-kilo bag, three times a week. My building has 14 '
            'floors and the watchman now counts for me.',
      ),
    ],
  ),
  (
    id: 'po-battery',
    kind: PostKind.question,
    by: Cast.kavya,
    hoursAgo: 147,
    text:
        'How do you keep a phone alive for five days? Mine died on day two '
        'last time.',
    replies: [
      (
        Cast.farooq,
        'Aeroplane mode, and keep it inside your sleeping bag at night. Cold '
            'eats half the battery.',
      ),
      (Cast.aditya, 'And one power bank between two people is enough.'),
    ],
  ),
  (
    id: 'po-shoelace',
    kind: PostKind.story,
    by: Cast.joel,
    hoursAgo: 163,
    text:
        'I grew up at sea level. At 3,400 metres I learnt that tying a '
        'shoelace can leave you out of breath.',
    replies: [(Cast.tsering, 'Come to my school. We played football there.')],
  ),
  (
    id: 'po-peanut',
    kind: PostKind.question,
    by: Cast.aditya,
    hoursAgo: 188,
    text:
        'Vegetarian and allergic to peanuts. Do organisers handle this, or '
        'should I carry my own food?',
    replies: [
      (
        DemoAccounts.organiser,
        'Tell us when you book and again at the first briefing. We keep the '
            'kitchen peanut-free when someone needs it, but bring your own '
            'bars.',
      ),
    ],
  ),
  (
    id: 'po-shepherd',
    kind: PostKind.story,
    by: Cast.siddharth,
    hoursAgo: 214,
    text:
        'Met a shepherd who has crossed the same pass every summer since 1987. '
        'He laughed at my trekking poles, then borrowed one.',
    replies: [],
  ),
  (
    id: 'po-tiffin',
    kind: PostKind.story,
    by: Cast.debjani,
    hoursAgo: 260,
    text:
        "Carried my grandfather's steel tiffin up because he always wanted to "
        'see snow. He is 84 and made me hold the phone up to every single peak '
        'on the call.',
    replies: [(Cast.zara, 'I am not crying at work, you are.')],
  ),
];

/// Posts about a kind of place in its season, with the test a trek in season
/// has to pass.
final List<(PostLine, bool Function(Trek trek, int month))> seasonalPosts = [
  (
    (
      id: 'po-bottle',
      kind: PostKind.story,
      by: Cast.sneha,
      hoursAgo: 15,
      text:
          'Well below zero at {camp}. My water bottle froze inside the tent, '
          'so the second night it slept in my bag with me.',
      replies: [
        (
          Cast.bikram,
          'Fill it with hot water before bed. Foot warmer first, drinking '
              'water later.',
        ),
      ],
    ),
    (trek, month) =>
        trek.nightTempC <= -4 && PackingList.conditionsFor(trek, month).contains(GearWhen.snow),
  ),
  (
    (
      id: 'po-flowers',
      kind: PostKind.story,
      by: Cast.divya,
      hoursAgo: 37,
      text:
          'Counted 31 kinds of flowers before lunch, then stopped counting '
          'because I kept walking into people.',
      replies: [(Cast.arnab, 'Which one was the best? Wrong answers only.')],
    ),
    (trek, month) => trek.scene.flora == Flora.blossom && month >= 7 && month <= 9,
  ),
  (
    (
      id: 'po-fort',
      kind: PostKind.story,
      by: Cast.omkar,
      hoursAgo: 50,
      text:
          'Reached the top of {trek} before sunrise and an uncle was already '
          'selling kanda bhaji. Full respect.',
      replies: [(DemoAccounts.member, 'That uncle has got me up that hill twice.')],
    ),
    (trek, _) => trek.region == TrekRegion.sahyadri,
  ),
  (
    (
      id: 'po-leeches',
      kind: PostKind.story,
      by: Cast.arnab,
      hoursAgo: 66,
      text:
          'Leeches: 14. Regrets: 0. Salt water in a spray bottle works better '
          'than loose salt when it is raining.',
      replies: [(Cast.meenakshi, 'I will be watching this trek on video.')],
    ),
    (trek, month) =>
        PackingList.conditionsFor(trek, month).contains(GearWhen.monsoon) &&
        trek.high.altitudeM < 2800,
  ),
  (
    (
      id: 'po-buransh',
      kind: PostKind.story,
      by: Cast.nikhil,
      hoursAgo: 75,
      text:
          'The whole hillside above {base} is red with buransh this week. Our '
          'cook made sherbet from the petals.',
      replies: [(Cast.debjani, 'Saving this for next March.')],
    ),
    (trek, month) => trek.region.isHimalayan && (month == 3 || month == 4),
  ),
  (
    (
      id: 'po-lake',
      kind: PostKind.story,
      by: Cast.zara,
      hoursAgo: 93,
      text:
          'The lake was so still that someone posted the photo upside down and '
          'nobody noticed until dinner.',
      replies: [],
    ),
    (trek, _) => trek.waypoints.any((point) => point.kind == WaypointKind.lake),
  ),
  (
    (
      id: 'po-salt',
      kind: PostKind.story,
      by: Cast.joel,
      hoursAgo: 112,
      text: 'Salt in my shoes, sand in my lunch, no complaints.',
      replies: [],
    ),
    (trek, _) => trek.waypoints.any((point) => point.kind == WaypointKind.beach),
  ),
  (
    (
      id: 'po-map',
      kind: PostKind.story,
      by: Cast.tsering,
      hoursAgo: 130,
      text:
          'A monk asked where I was walking to. I showed him my map. He said '
          'the map was wrong and drew me a better one.',
      replies: [(Cast.siddharth, 'Frame that map.'), (Cast.tsering, 'It is on my wall.')],
    ),
    (trek, _) => trek.region == TrekRegion.ladakh,
  ),
  (
    (
      id: 'po-two-am',
      kind: PostKind.story,
      by: Cast.fatima,
      hoursAgo: 154,
      text:
          'Left camp at two in the morning and reached {high} at six. Nobody '
          'said a word for a while, and then everybody asked for chai.',
      replies: [],
    ),
    (trek, _) => trek.days >= 3 && trek.waypoints.any((point) => point.kind == WaypointKind.summit),
  ),
];
