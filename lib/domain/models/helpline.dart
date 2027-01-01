class Helpline {
  const Helpline({
    required this.name,
    required this.number,
    required this.detail,
    this.states = const [],
  });

  final String name;
  final String number;
  final String detail;

  /// Where it works. Empty means all of India.
  final List<String> states;

  bool worksIn(String state) => states.isEmpty || states.contains(state);
}
