import 'models/trek.dart';

/// Whether the access note of [trek] warns of avalanches, in the months they
/// come down.
bool avalancheAlert(Trek trek, int month) =>
    const {12, 1, 2, 3}.contains(month) && _avalanche.hasMatch(trek.accessNote);

/// Cuts a long access note in two where there is no room for all of it: what
/// decides, and the rest.
///
/// It is cut after the sentence that answers the question, never inside one.
/// A sentence that starts with "But" takes back part of the one before it, so it
/// is not left behind. Nor is the first one that speaks of avalanches, wherever
/// it stands.
({String lead, String rest}) splitNote(String note) {
  const enough = 90;
  final sentences = note.trim().split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9])'));
  var taken = 1, length = sentences.first.length;
  while (taken < sentences.length && (length < enough || sentences[taken].startsWith('But '))) {
    length += 1 + sentences[taken++].length;
  }
  final lead = sentences.take(taken).toList(), rest = sentences.skip(taken).toList();
  if (!lead.any(_avalanche.hasMatch)) {
    final warning = rest.indexWhere(_avalanche.hasMatch);
    if (warning >= 0) lead.add(rest.removeAt(warning));
  }
  return (lead: lead.join(' '), rest: rest.join(' '));
}

final _avalanche = RegExp('avalanche', caseSensitive: false);
