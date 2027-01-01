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
