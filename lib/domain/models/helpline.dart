class Helpline {
  const Helpline({
    required this.name,
    required this.numbers,
    required this.detail,
    this.allDay = false,
    this.states = const [],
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

  /// Set when it serves a single district.
  final String? district;

  String get number => numbers.first;

  bool worksIn(String state) => states.isEmpty || states.contains(state);
}
