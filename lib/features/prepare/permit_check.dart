import 'package:material_ui/material_ui.dart';

import '../../domain/domain.dart';

/// One thing a trek asks for, read once more for what can be done about it.
@immutable
class PermitAsk {
  const PermitAsk(this.permit);

  final Permit permit;

  String get name => permit.name;

  static final _someOnly = RegExp(r'foreign|\bonly\b|^camping', caseSensitive: false);
  static final _site = RegExp(
    r'\b(?:[a-z0-9-]+\.)+(?:gov\.in|nic\.in|com|org|in)\b(?:/[\w/-]*\w)?',
    caseSensitive: false,
  );
  static final _phone = RegExp(r'\+91[\d ]{8,}\d');

  /// Asked of some people only: foreign nationals, those who camp. These are
  /// listed apart, so that nobody counts a paper they do not need.
  bool get sometimes =>
      _someOnly.hasMatch(name) || permit.note.startsWith('Foreign nationals only');

  /// The web page to apply on, when the place to go is one.
  String? get site => _site.firstMatch(permit.where)?[0];

  /// Only when the place names its own number. Digits are passed on as they
  /// stand.
  String? get phone => _phone.firstMatch(permit.where)?[0];
}

/// What a trek asks for, and how much of it is sorted out.
@immutable
class PermitCheck {
  PermitCheck(this.trek, this._done, {required this.month})
    : asks = [for (final permit in trek.permits) PermitAsk(permit)];

  final Trek trek;
  final Set<String> _done;

  /// The month of the trip, or this month when there is no date.
  final int month;
  final List<PermitAsk> asks;

  late final List<PermitAsk> everyone = [
    for (final ask in asks)
      if (!ask.sometimes) ask,
  ];
  late final List<PermitAsk> some = [
    for (final ask in asks)
      if (ask.sometimes) ask,
  ];

  bool isDone(PermitAsk ask) => _done.contains(ask.name);

  late final int sorted = everyone.where(isDone).length;
  int get left => everyone.length - sorted;
  bool get needsNone => everyone.isEmpty;
  bool get allSorted => left == 0;

  /// Whether papers are all that stands in the way. They are not when the
  /// trek is shut or restricted, or it is the wrong time of the year.
  bool get papersAreEnough =>
      trek.access != Access.closed &&
      trek.access != Access.restricted &&
      !trek.avoidMonths.contains(month);

  /// How far the barrier is up, 0 to 1. Papers alone never open a trek that is
  /// shut for another reason.
  double get lift {
    final share = needsNone ? 1.0 : sorted / everyone.length;
    return papersAreEnough ? share : share * .22;
  }

  bool get isOpen => papersAreEnough && allSorted;

  /// Where things stand, in a few words.
  String get standing => switch (this) {
    _ when needsNone => 'No permit needed',
    _ when allSorted => everyone.length == 1 ? 'Sorted out' : 'All ${everyone.length} sorted out',
    _ when sorted == 0 => everyone.length == 1 ? 'One to sort out' : '$left to sort out',
    _ => '$sorted of ${everyone.length} sorted out',
  };
}
