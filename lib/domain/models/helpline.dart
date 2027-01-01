class Helpline {
  const Helpline({
    required this.name,
    required this.numbers,
    required this.detail,
    this.allDay = false,
    this.states = const [],
    this.notIn = const [],
    this.district,
  });

  final String name;

  /// At least one, the best to try first.
  final List<String> numbers;
  final String detail;

  /// Answered day and night. False also when nobody could confirm it.
  final bool allDay;

  /// Where it works. Empty means all of India.
  final List<String> states;

  /// The states a national number leaves out.
  final List<String> notIn;

  /// Set when it serves a single district.
  final String? district;

  String get number => numbers.first;

  bool worksIn(String state) =>
      (states.isEmpty || states.contains(state)) && !notIn.contains(state);

  /// The first number that rings from anywhere in India: a mobile, or a
  /// landline with its area code. Short ones reach whoever serves the place the
  /// caller is in.
  String? get numberFromAfar =>
      numbers.where((number) => number.replaceAll(RegExp(r'\D'), '').length >= 10).firstOrNull;
}

/// The control room to ring for somebody who is out where [lines] are for, from
/// anywhere in India. Null when only short numbers are known there.
({String name, String number})? controlRoomFromAfar(Iterable<Helpline> lines) {
  for (final line in lines) {
    if (line.states.isEmpty || !line.name.toLowerCase().contains('control room')) continue;
    if (line.numberFromAfar case final number?) {
      // "State control room, landline" says nothing to somebody in another one.
      final name = line.name.split(',').first;
      final isLocal = RegExp(r'^(State|Union|Control)').hasMatch(name);
      return (name: isLocal ? '$name of ${line.states.first}' : name, number: number);
    }
  }
  return null;
}

/// Who to call in [state], best first: 112, then the [district]'s control room,
/// then the state's own numbers, then the ones that work all over India.
///
/// No number comes twice. A state's own entry also pushes out the national one
/// of the same name: in the Andamans an ambulance is 102, and 108 is no use.
///
/// With a [district], the control rooms of other districts are left out.
/// Without one they all follow the state's numbers, to pick from.
List<Helpline> helplinesFor(Iterable<Helpline> all, String state, {String? district}) {
  final local = all.where((line) => line.states.contains(state)).toList();
  final replaced = {for (final line in local) line.name};
  final national = all.where(
    (line) => line.states.isEmpty && line.worksIn(state) && !replaced.contains(line.name),
  );

  final listed = <String>{};
  Iterable<Helpline> fresh(Helpline line) sync* {
    final numbers = [
      for (final number in line.numbers)
        if (listed.add(number.replaceAll(RegExp(r'\D'), ''))) number,
    ];
    if (numbers.isEmpty) return;
    yield Helpline(
      name: line.name,
      numbers: numbers,
      detail: line.detail,
      allDay: line.allDay,
      states: line.states,
      notIn: line.notIn,
      district: line.district,
    );
  }

  return [
    ...national.where((line) => line.numbers.contains('112')),
    ...local.where((line) => line.district != null && line.district == district),
    ...local.where((line) => line.district == null),
    if (district == null) ...local.where((line) => line.district != null),
    ...national,
  ].expand(fresh).toList();
}
