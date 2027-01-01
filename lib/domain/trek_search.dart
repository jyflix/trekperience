import 'dart:math' as math;

import 'models/trek.dart';

/// Finding a trek by what somebody types.
///
/// A name from one of a dozen Indian languages has no single spelling in Latin
/// letters, most people know the town and not the trek, and many type in Hindi.
/// So this reads a trek's name, the places on the way and how to get there, and
/// folds the usual spellings on to one another.
///
/// Every word has to be found. In the name it may stand anywhere ("kantha");
/// elsewhere it has to begin a word, or "aru" would find Mangaluru.
bool trekAnswers(Trek trek, String typed) {
  final words = _wanted(typed);
  if (words.isEmpty) return true;
  final page = _pageOf(trek);
  return words.every((word) => page.named(word) || page.says(word)) || page.hasJoined(words.join());
}

/// Whether the trek itself is called that, and not only a place near it.
bool trekIsCalled(Trek trek, String typed) {
  final words = _wanted(typed), page = _pageOf(trek);
  return words.isNotEmpty && (words.every(page.named) || page.joinedName.contains(words.join()));
}

/// The trek whose name is a slip of the thumb away from what was [typed], for
/// "Did you mean". The word may still be unfinished. Null when nothing is close.
Trek? nearestName(Iterable<Trek> treks, String typed) {
  final text = _wanted(typed).join();
  if (text.length < 4) return null;
  Trek? best;
  var least = math.max(1, text.length ~/ 4) + 1;
  for (final trek in treks) {
    final page = _pageOf(trek);
    for (final word in {page.joinedName, ...page.name.split(' ')}) {
      if (word.length < 4 || _kinds.contains(word)) continue;
      final slips = _slips(text, word);
      if (slips < least) {
        best = trek;
        least = slips;
      }
    }
  }
  return best;
}

/// The same name, however it is spelt: "Har Ki Doon", "Kedarkanta", "Dzüko" and
/// "हरिश्चन्द्रगड" all have to find their trek. For comparing, never for
/// showing.
String foldSpelling(String text) {
  var s = text.toLowerCase();
  for (final MapEntry(:key, :value) in _accents.entries) {
    s = s.replaceAll(key, value);
  }
  s = s.replaceAll(RegExp('[^a-z0-9\u0900-\u097F]+'), ' ').trim();
  for (final (from, to) in _sounds) {
    s = s.replaceAll(from, to);
  }
  // न् before another consonant may be written as the dot above it.
  s = s.replaceAll(RegExp('[ङञणनम]\u094D(?=[क-ह])'), '\u0902');
  // Pairs only: "zzzz" is no spelling of z, and should find nothing.
  return s.replaceAllMapped(RegExp(r'([a-z])\1'), (m) => m[1]!);
}

const _accents = {
  'ā': 'a', 'ī': 'i', 'ū': 'u', 'ü': 'u', 'ö': 'o', 'é': 'e', //
  'ṇ': 'n', 'ṭ': 't', 'ḍ': 'd', 'ś': 'sh', 'ṣ': 'sh',
};

const _sounds = [
  ('oo', 'u'), ('ou', 'o'), ('oe', 'o'), ('ee', 'i'), ('ph', 'f'), //
  ('kh', 'k'), ('gh', 'g'), ('chh', 'ch'), ('th', 't'), ('dh', 'd'), ('bh', 'b'), ('sh', 's'),
  ('hm', 'm'), ('mh', 'm'), ('dz', 'z'), ('w', 'v'), ('y', 'i'),
  ('ँ', 'ं'), ('ळ', 'ल'), ('\u093C', ''), ('ी', 'ि'), ('ू', 'ु'), ('ई', 'इ'), ('ऊ', 'उ'),
];

/// What is typed around a name without being part of it.
const _filler = {
  'trek', 'treks', 'trekking', 'hike', 'hikes', 'near', 'from', 'in', 'at', //
  'to', 'the', 'for', 'of', 'and', 'best', 'with',
};

/// Words that many names end in and nobody is looking for on their own.
const _kinds = {'pas', 'lake', 'lakes', 'peak', 'fort', 'valei', 'pass', 'trek'};

/// Cities by the names that are still on everybody's lips.
const _oldNames = {
  'bangalore': 'bengaluru', 'bombay': 'mumbai', 'poona': 'pune', 'mangalore': 'mangaluru', //
  'cochin': 'kochi', 'joshimath': 'jyotirmath', 'trivandrum': 'thiruvananthapuram',
};

List<String> _wanted(String typed) {
  return [
    for (final word in typed.toLowerCase().split(RegExp(r'\s+')))
      if (!_filler.contains(word))
        ...foldSpelling(_oldNames[word] ?? word).split(' ').where((part) => part.isNotEmpty),
  ];
}

/// Everything a trek can be found by, folded once.
class _Page {
  _Page(Trek trek)
    : name = foldSpelling('${trek.name} ${trek.devanagari} ${_alsoCalled[trek.id] ?? ''}'),
      text = foldSpelling(
        [
          trek.region.label,
          trek.state,
          _stateWords[trek.state] ?? '',
          trek.district,
          trek.base.name,
          trek.high.name,
          for (final place in trek.waypoints) place.name,
          trek.gettingThere,
          trek.difficulty.label,
          trek.tagline,
          ...trek.highlights,
          if (trek.days <= 2) 'weekend',
          if (trek.beginnerFriendly) 'beginners',
        ].join(' '),
      ),
      months = [for (final month in trek.bestMonths) _months[month - 1]];

  final String name, text;
  final List<String> months;

  late final String joinedName = name.replaceAll(' ', '');
  late final String _joinedText = text.replaceAll(' ', '');

  /// The last "a" comes and goes: Kudremukh is Kudremukha in Kannada.
  bool named(String word) =>
      joinedName.contains(word) ||
      (word.length > 5 && word.endsWith('a') && joinedName.contains(_cut(word)));

  bool says(String word) =>
      ' $text'.contains(' $word') ||
      (word.length > 3 && months.any((month) => month.startsWith(word))) ||
      months.contains(word);

  /// "mcleodganj" for McLeod Ganj, "goecha la" for Goechala.
  bool hasJoined(String word) =>
      joinedName.contains(word) || (word.length > 5 && _joinedText.contains(word));

  static String _cut(String word) => word.substring(0, word.length - 1);
}

/// Folding a trek's text on every key press would be wasteful.
final _pages = Expando<_Page>('what a trek can be found by');
_Page _pageOf(Trek trek) => _pages[trek] ??= _Page(trek);

final _months = [
  for (final month in const [
    'january', 'february', 'march', 'april', 'may', 'june', //
    'july', 'august', 'september', 'october', 'november', 'december',
  ])
    foldSpelling(month),
];

/// Other names people look for. Only ever searched, never shown.
const _alsoCalled = {
  'chadar': 'frozen river zanskar',
  'double-decker-root-bridge': 'living root bridges cherrapunjee',
  'goechala': 'kanchenjunga kangchenjunga khangchendzonga',
  'hampta-pass': 'hamta',
  'harihar-fort': 'harshagad harihar gad',
  'guru-shikhar': 'mt abu',
  'kashmir-great-lakes': 'kgl sonmarg',
  'kuari-pass': 'kwari kuwari curzon auli',
  'kudremukh': 'kuduremukha chikmagalur',
  'kumara-parvatha': 'pushpagiri coorg',
  'markha-valley': 'hemis national park',
  'rajmachi': 'lonavla',
  'triund': 'dharamshala dharamsala त्रिउंड',
  'valley-of-flowers': 'vof phoolon ki ghati',
};

const _stateWords = {
  'Andaman and Nicobar Islands': 'अंडमान निकोबार',
  'Himachal Pradesh': 'hp हिमाचल प्रदेश',
  'Jammu and Kashmir': 'jk जम्मू कश्मीर',
  'Karnataka': 'कर्नाटक',
  'Kerala': 'केरल',
  'Ladakh': 'लद्दाख',
  'Maharashtra': 'महाराष्ट्र',
  'Meghalaya': 'मेघालय',
  'Nagaland': 'नागालैंड',
  'Rajasthan': 'राजस्थान',
  'Sikkim': 'सिक्किम',
  'Uttarakhand': 'uttrakhand uttaranchal उत्तराखंड',
  'West Bengal': 'पश्चिम बंगाल',
};

/// Letters to add, drop, change or swap with their neighbour to get from
/// [typed] to [word], or to the beginning of it from five letters on.
int _slips(String typed, String word) {
  final rows = [List.generate(word.length + 1, (i) => i)];
  for (var i = 1; i <= typed.length; i++) {
    final above = rows.last, row = [i, ...List.filled(word.length, 0)];
    for (var j = 1; j <= word.length; j++) {
      var least = math.min(
        above[j - 1] + (typed[i - 1] == word[j - 1] ? 0 : 1),
        math.min(above[j], row[j - 1]) + 1,
      );
      if (i > 1 && j > 1 && typed[i - 1] == word[j - 2] && typed[i - 2] == word[j - 1]) {
        least = math.min(least, rows[i - 2][j - 2] + 1);
      }
      row[j] = least;
    }
    rows.add(row);
  }
  return typed.length < 5 ? rows.last.last : rows.last.reduce(math.min);
}
