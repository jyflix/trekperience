import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/util/format.dart';
import 'units.dart';

/// [text] with its heights and climbs in feet, for people who chose feet:
/// "a slope to 3,734 m" becomes "a slope to 12,250 ft".
///
/// Distances are written in metres too, "600 m further on", and those have to
/// stay. So a number is only touched when its size or the words next to it say
/// that it goes up or down. What cannot be told apart is left as it was written.
String heightsInFeet(String text) => text.replaceAllMapped(_metres, (found) {
  final m = found as RegExpMatch;
  final from = m.namedGroup('from'), to = m.namedGroup('to')!;
  final before = text.substring(0, m.start), after = text.substring(m.end);
  if (!_isHeight(_read(to), before, after)) return m[0]!;
  final top = Format.altitude(_read(to), feet: true);
  if (from == null) return top;
  final foot = Format.count(Format.altitudeValue(_read(from), feet: true));
  return '$foot${m.namedGroup('between')}$top';
});

int _read(String number) => int.parse(number.replaceAll(',', ''));

const _number = r'(?:\d{1,2},\d{3}|\d{1,3})';

/// "3,810 m", "4,150 to 4,600 m", "3,000–3,400 m".
final _metres = RegExp(
  '(?<![\\d.,₹])(?:(?<from>$_number)(?<between> (?:to|and|or) |[-–]))?'
  '(?<to>$_number)[ \u00a0]m(?![\\w/²³])',
);

/// Words that make it the length of something, whatever stands before it.
final _length = RegExp(
  r'^ (?:further|farther|away|along|long|wide|apart|ahead|walk|stretch|on foot|on(?=[,.;]|$)'
  r'|of (?:the )?(?:\w+ )?(?:path|road|track|trail|ground|boardwalk|beach)'
  r'|(?:up|down) the (?:road|path|track|trail|lane|valley|river|stream|beach))\b',
);

/// Words that make it a length unless a climb was spoken of.
final _wayThere = RegExp(r'^ (?:from|before|beyond|past|through|into|inside|later)\b');
final _walked = RegExp(
  r'\b(?:walk|after|within|every|another|next|last|for|move|continue)(?: \w+ly| about| almost)? $',
);

final _climbAfter = RegExp(
  r'^ (?:of )?(?:back )?(?:up|down|higher|lower|climb|ascent|descent|jump|gain|drop)\b'
  r'|^ to the (?:\w+ )?climb\b',
);
final _climbBefore = RegExp(
  r'\b(?:climbs?|climbing|gains?|gaining|loses?|losing|drops?|dropping|falls?|rises?|rising'
  r'|descends?|go down(?: at once,)?|sleep|the height you sleep at by more than|lifts you|advised'
  r'|climb of the trek at|(?:point|top|summit) (?:at|is)|(?:climb|night) is)'
  r'(?: (?:by|about|almost|nearly|over|another|some|usually|at least))* $',
  caseSensitive: false,
);

/// "at 826 m", and "Shrivardhan, 826 m".
final _placeBefore = RegExp(
  r'\b(?:at|to|above|below|near)(?: about| nearly| almost)? $|[A-Z]\w+, $',
);

bool _isHeight(int metres, String before, String after) {
  if (_length.hasMatch(after)) return false;
  if (_climbAfter.hasMatch(after) || _climbBefore.hasMatch(before)) return true;
  if (_wayThere.hasMatch(after) || _walked.hasMatch(before)) return false;
  // Nobody writes the length of a path as 2,900 m.
  if (metres >= 1500) return true;
  if (metres >= 1000 && after.startsWith(' above')) return true;
  return metres >= 500 && _placeBefore.hasMatch(before);
}

final _loose = RegExp(r'(\d) (m|km|ft)\b');

extension HeightsInText on WidgetRef {
  /// [text] with its heights in the unit this person chose, and every unit on
  /// the line of its number.
  String heightsIn(String text) => (feet ? heightsInFeet(text) : text).replaceAllMapped(
    _loose,
    (found) => '${found[1]}\u00a0${found[2]}',
  );
}

/// A [Text] from the catalogue, with its heights in the unit this person chose.
class HeightText extends ConsumerWidget {
  const HeightText(
    this.text, {
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
    super.key,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Text(
    ref.heightsIn(text),
    style: style,
    maxLines: maxLines,
    overflow: overflow,
    textAlign: textAlign,
  );
}
