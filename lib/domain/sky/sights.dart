import 'bodies.dart';

/// Something in the sky that has a name.
///
/// Every pairing of an Indian name with a star was checked against at least two
/// sources, on 1 January 2027. Where they disagreed or only one was found
/// (Ardra for Betelgeuse, Brahmahridaya for Capella) it was left out.
///
/// - The nakshatras (Krittika, Rohini, Punarvasu, Magha, Hasta, Chitra, Swati,
///   Jyeshtha, Shravana, Abhijit): the star table in the Brihat Samhita's 1884
///   translation (wisdomlib.org, doc228915); Wikipedia, "List of Nakshatras";
///   All Skies Encyclopaedia, "Indian Names" (ase.exopla.net).
/// - Saptarishi, its stars, Arundhati: Wikipedia, "Saptarshi" and "Mizar and
///   Alcor"; M. Vahia and G. Halkare, "Aspects of Gond astronomy", J. Astron.
///   Hist. Heritage 16 (2013), also for the cot and the thieves.
/// - Dhruva: R. N. Iyengar, Indian J. Hist. Sci. 46 (2011); Wikipedia, "Dhruva".
/// - Mriga and the arrow: B. G. Tilak, "Orion", ch. 5; thisday.app, "Kalpurush
///   or Mriga".
/// - Lubdhaka: R. H. Allen, "Star Names", Canis Major; Wikipedia, "Sirius".
/// - Agastya: Indian J. Hist. Sci. 51.1 and 51.3 (2016); Brihat Samhita, ch. 12.
/// - Trishanku: Wikipedia, "Trishanku"; Amar Chitra Katha, "Trishanku and
///   Vishwamitra".
/// - Sharmishtha: Wikipedia, "Cassiopeia"; A. L. Basham, "The Wonder That Was
///   India", list of constellations; the same list and PAAC, "Cygnus", for
///   Hamsa.
/// - Vrishchika: Wikipedia, "Vrishchika"; Charak Samhita Online, "Vrishchika".
/// - Akash Ganga: Wiktionary and Wikipedia, "Akash Ganga".
/// - The planets and their days: Wikipedia, "Graha"; Exotic India, "Navagraha".
class Sight {
  const Sight({
    required this.id,
    required this.name,
    required this.devanagari,
    required this.western,
    required this.story,
    this.lines = const [],
    this.stars = const [],
    this.planet,
    this.worth = 0,
    this.needs = 2,
    this.zoom = 1,
    this.listed = true,
  });

  final String id;

  /// What people here call it. The western name where no Indian one could be
  /// confirmed; [devanagari] is then empty.
  final String name;
  final String devanagari;

  /// "the Plough", "Sirius".
  final String western;

  /// Two or three sentences for the card.
  final String story;

  /// How the figure is drawn, as runs of Hipparcos numbers.
  final List<List<int>> lines;

  /// The stars it is made of besides those in [lines].
  final List<int> stars;
  final Planet? planet;

  /// How much it is worth looking for, 0 to 10.
  final double worth;

  /// The sky must show stars of this magnitude before it can be made out.
  final double needs;

  /// How close to come when looking at it. More than 1 for what is small.
  final double zoom;

  /// Whether "What is up" names it.
  final bool listed;

  Set<int> get all => {...stars, for (final line in lines) ...line};
}

abstract final class Sights {
  static const moon = Sight(
    id: 'moon',
    name: 'Chandra',
    devanagari: 'चंद्र',
    western: 'the Moon',
    worth: 9,
    story:
        'Look where it stands among the stars tonight, and again tomorrow: it will have moved on '
        'to the east by a little more than a fist at the end of your arm.',
  );

  static const milkyWay = Sight(
    id: 'milky-way',
    name: 'Akash Ganga',
    devanagari: 'आकाशगंगा',
    western: 'the Milky Way',
    worth: 8.5,
    needs: 5.4,
    story:
        'The Ganga of the sky. It is the light of stars too many and too far to tell apart. '
        'Keep your torch off for twenty minutes and it slowly comes out.',
  );

  static const planets = <Sight>[
    Sight(
      id: 'shukra',
      name: 'Shukra',
      devanagari: 'शुक्र',
      western: 'Venus',
      planet: Planet.venus,
      worth: 9.5,
      story:
          'Brighter than any star. It never strays far from the Sun, so it shows after sunset or '
          'before dawn and never at midnight. Shukravar, Friday, is its day.',
    ),
    Sight(
      id: 'guru',
      name: 'Guru',
      devanagari: 'गुरु',
      western: 'Jupiter',
      planet: Planet.jupiter,
      worth: 9,
      story:
          'Bright, and steady where the stars twinkle. With binoculars held still against a rock '
          'you may see some of its moons, in a line beside it. Guruvar, Thursday, is its day.',
    ),
    Sight(
      id: 'mangal',
      name: 'Mangal',
      devanagari: 'मंगल',
      western: 'Mars',
      planet: Planet.mars,
      worth: 7.5,
      story:
          'The reddish one that does not twinkle. Over some weeks you can see it move from star to '
          'star. Mangalvar, Tuesday, is its day.',
    ),
    Sight(
      id: 'shani',
      name: 'Shani',
      devanagari: 'शनि',
      western: 'Saturn',
      planet: Planet.saturn,
      worth: 7,
      story:
          'Pale yellow and in no hurry: it takes some 29 years to go once round the sky. '
          'Shanivar, Saturday, is its day.',
    ),
    Sight(
      id: 'budh',
      name: 'Budh',
      devanagari: 'बुध',
      western: 'Mercury',
      planet: Planet.mercury,
      worth: 6,
      story:
          'Hard to catch. It keeps so close to the Sun that it only shows low in the dusk or the '
          'dawn, for a few weeks at a time. Budhvar, Wednesday, is its day.',
    ),
  ];

  static const dhruva = Sight(
    id: 'dhruva',
    name: 'Dhruva',
    devanagari: 'ध्रुव',
    western: 'Polaris, the Pole Star',
    stars: [11767],
    worth: 7.8,
    needs: 2.6,
    story:
        'The one star that stays where it is, and it is always north. Face it, and east is on your '
        'right. They tell of a young prince, sent away from his father\'s court, who prayed so '
        'steadily that he was given the place in the sky that never moves. It tells you which way '
        'you face, not where the trail goes.',
  );

  static const figures = <Sight>[
    Sight(
      id: 'mriga',
      name: 'Mriga',
      devanagari: 'मृग',
      western: 'Orion',
      lines: [
        [27989, 25336, 25930, 24436, 27366, 26727, 27989],
        [25930, 26311, 26727],
        [27989, 26207, 25336],
      ],
      worth: 9.2,
      story:
          'A deer. The three stars in a short row are the arrow that hit it. Follow the row one '
          'way and you come to Lubdhaka, the hunter; follow it the other way and you come to '
          'Rohini.',
    ),
    Sight(
      id: 'saptarishi',
      name: 'Saptarishi',
      devanagari: 'सप्तर्षि',
      western: 'the Plough',
      lines: [
        [67301, 65378, 62956, 59774, 54061, 53910, 58001, 59774],
      ],
      worth: 8.8,
      needs: 3.2,
      story:
          'Seven sages. Draw a line through the two stars at the end of the pan, go on five times '
          'as far, and you reach Dhruva, which is always north. The Gond see a cot here, and three '
          'thieves coming to steal it.',
    ),
    Sight(
      id: 'krittika',
      name: 'Krittika',
      devanagari: 'कृत्तिका',
      western: 'the Pleiades',
      lines: [
        [17847, 17702, 17608, 17499, 17531, 17573, 17702],
      ],
      worth: 8.4,
      needs: 4.2,
      zoom: 5,
      story:
          'A tight little bunch. Count them: most people get to six, sharp eyes to more. In the '
          'story they are the six mothers who nursed Kartikeya.',
    ),
    Sight(
      id: 'lubdhaka',
      name: 'Lubdhaka',
      devanagari: 'लुब्धक',
      western: 'Sirius',
      stars: [32349],
      worth: 8.3,
      needs: 0,
      story:
          'The brightest star of all. The name means the hunter, and it was his arrow that hit '
          'Mriga. When it is low it flashes red, green and blue. That is the air, not the star.',
    ),
    Sight(
      id: 'agastya',
      name: 'Agastya',
      devanagari: 'अगस्त्य',
      western: 'Canopus',
      stars: [30438],
      worth: 7.9,
      needs: 0,
      story:
          'Second only to Lubdhaka, and always in the south. From the Himalaya it barely clears the '
          'ridge. It carries the name of the sage who, they say, made the Vindhya bow down. Its '
          'return in the morning sky told people that the rains were ending.',
    ),
    Sight(
      id: 'vrishchika',
      name: 'Vrishchika',
      devanagari: 'वृश्चिक',
      western: 'Scorpius',
      lines: [
        [78820, 78401, 80112, 80763, 81266, 82396, 82514, 82729, 84143, 86228, 87073, 86670],
        [86670, 85927, 85696],
        [78265, 80112],
      ],
      worth: 8.2,
      needs: 3.2,
      story:
          'A scorpion, and it looks like one: claws, a red heart, and a long tail that curls up at '
          'the end. Beside the tail Akash Ganga is at its brightest.',
    ),
    Sight(
      id: 'rohini',
      name: 'Rohini',
      devanagari: 'रोहिणी',
      western: 'Aldebaran',
      stars: [21421],
      worth: 6.8,
      needs: 1.5,
      story:
          'An orange star not far from Krittika. In the story the Moon has 27 wives and keeps going '
          'back to this one. Her father curses him for it, and that is why he fades away and grows '
          'again every month.',
    ),
    Sight(
      id: 'swati',
      name: 'Swati',
      devanagari: 'स्वाति',
      western: 'Arcturus',
      stars: [69673],
      worth: 7,
      needs: .6,
      story:
          'Follow the curved handle of Saptarishi and you land on it. They say that a raindrop '
          'which falls into an oyster under Swati becomes a pearl.',
    ),
    Sight(
      id: 'chitra',
      name: 'Chitra',
      devanagari: 'चित्रा',
      western: 'Spica',
      stars: [65474],
      worth: 6.2,
      needs: 1.6,
      story:
          'From the handle of Saptarishi to Swati, and on along the same curve. The month of '
          'Chaitra has its name from here: its full moon stands near this star.',
    ),
    Sight(
      id: 'jyeshtha',
      name: 'Jyeshtha',
      devanagari: 'ज्येष्ठा',
      western: 'Antares',
      stars: [80763],
      worth: 6.4,
      needs: 1.6,
      story:
          'The red heart of Vrishchika. The name means the eldest, and the month of Jyeshtha is '
          'named after it.',
    ),
    Sight(
      id: 'abhijit',
      name: 'Abhijit',
      devanagari: 'अभिजित्',
      western: 'Vega',
      stars: [91262],
      worth: 7.2,
      needs: .6,
      story:
          'Blue-white, and one of the brightest. In the Mahabharata she is the younger sister of '
          'Rohini, who left for the forest because she wanted to be first.',
    ),
    Sight(
      id: 'shravana',
      name: 'Shravana',
      devanagari: 'श्रवण',
      western: 'Altair',
      lines: [
        [97278, 97649, 98036],
      ],
      worth: 6.3,
      needs: 3,
      story:
          'Three stars in a short line, the middle one bright. The name has to do with hearing, and '
          'its sign is an ear. The month of Shravana is named after it.',
    ),
    Sight(
      id: 'hamsa',
      name: 'Hamsa',
      devanagari: 'हंस',
      western: 'Cygnus, the Swan',
      lines: [
        [102098, 100453, 98110, 95947],
        [102488, 100453, 97165],
      ],
      worth: 6.6,
      needs: 3.4,
      story:
          'A swan that flies along Akash Ganga with its neck stretched out. The bright star is its '
          'tail.',
    ),
    Sight(
      id: 'sharmishtha',
      name: 'Sharmishtha',
      devanagari: 'शर्मिष्ठा',
      western: 'Cassiopeia',
      lines: [
        [8886, 6686, 4427, 3179, 746],
      ],
      worth: 6.9,
      needs: 3.2,
      story:
          'Five stars that make an M or a W. It stands across from Saptarishi with Dhruva in '
          'between, so when one is down behind the ridge the other is up. In the stories '
          'Sharmishtha is the daughter of a king.',
    ),
    Sight(
      id: 'punarvasu',
      name: 'Punarvasu',
      devanagari: 'पुनर्वसु',
      western: 'Castor and Pollux',
      lines: [
        [36850, 37826],
      ],
      worth: 5.8,
      story:
          'Two bright stars side by side. The name is read as the two who bring good things back.',
    ),
    Sight(
      id: 'magha',
      name: 'Magha',
      devanagari: 'मघा',
      western: 'Regulus',
      lines: [
        [49669, 49583, 50583, 50335, 48455, 47908],
      ],
      worth: 5.9,
      needs: 3.4,
      story:
          'The bright star at the foot of a hook. The name means something like bountiful, and the '
          'month of Magha is named after it.',
    ),
    Sight(
      id: 'hasta',
      name: 'Hasta',
      devanagari: 'हस्त',
      western: 'Corvus',
      lines: [
        [59803, 60965, 61359, 59316, 59803],
        [59316, 59199],
      ],
      worth: 5.2,
      needs: 3.6,
      story: 'The hand: five stars for five fingers, in an empty part of the sky near Chitra.',
    ),
    Sight(
      id: 'trishanku',
      name: 'Trishanku',
      devanagari: 'त्रिशंकु',
      western: 'the Southern Cross',
      lines: [
        [61084, 60718],
        [62434, 59747],
      ],
      worth: 8,
      story:
          'King Trishanku wanted to enter heaven as he was. The gods threw him out, the sage '
          'Vishwamitra stopped his fall, and there he hangs, in between. Only the south of India '
          'sees him well.',
    ),
    Sight(
      id: 'arundhati',
      name: 'Vasishtha and Arundhati',
      devanagari: 'वसिष्ठ, अरुंधती',
      western: 'Mizar and Alcor',
      stars: [65378, 65477],
      needs: 4.2,
      zoom: 5,
      listed: false,
      story:
          'The bright one is Vasishtha, one of the seven sages. The faint one close beside it is '
          'Arundhati, his wife. At many weddings the couple is taken outside and shown the two.',
    ),
  ];

  static const _noName =
      'We have not found an Indian name for it that two good sources agree on, so we give none.';

  /// Bright stars that people will point at and ask about.
  static const others = <Sight>[
    Sight(
      id: 'capella',
      name: 'Capella',
      devanagari: '',
      western: '',
      stars: [24608],
      listed: false,
      story: 'Yellowish, and one of the brightest in the north. $_noName',
    ),
    Sight(
      id: 'procyon',
      name: 'Procyon',
      devanagari: '',
      western: '',
      stars: [37279],
      listed: false,
      story: 'On the way from Lubdhaka to Punarvasu. $_noName',
    ),
    Sight(
      id: 'fomalhaut',
      name: 'Fomalhaut',
      devanagari: '',
      western: '',
      stars: [113368],
      listed: false,
      story: 'All by itself in an empty part of the southern sky. $_noName',
    ),
    Sight(
      id: 'achernar',
      name: 'Achernar',
      devanagari: '',
      western: '',
      stars: [7588],
      listed: false,
      story: 'Low in the south, and higher the further south you go. $_noName',
    ),
    Sight(
      id: 'rigil',
      name: 'Rigil Kentaurus',
      devanagari: '',
      western: 'Alpha Centauri',
      stars: [71683],
      listed: false,
      story:
          'The nearest bright star after the Sun. Its light is a little over four years old. With '
          'Hadar beside it, it points to Trishanku.',
    ),
    Sight(
      id: 'hadar',
      name: 'Hadar',
      devanagari: '',
      western: 'Beta Centauri',
      stars: [68702],
      listed: false,
      story: 'With Rigil Kentaurus beside it, it points to Trishanku. $_noName',
    ),
  ];

  static const all = <Sight>[moon, milkyWay, ...planets, dhruva, ...figures, ...others];

  static Sight? byId(String id) => all.where((s) => s.id == id).firstOrNull;
}
