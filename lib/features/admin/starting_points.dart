import '../../data/catalog/safety_data.dart';
import '../../domain/domain.dart';

/// A message that only has to be finished.
typedef StartingPoint = ({AdvisoryLevel level, String title, String body});

/// What is worth telling people at this time of the year, the most pressing
/// first. The words are those of the safety pages, so that nobody has to write
/// safety advice from memory.
List<StartingPoint> startingPoints(int month) {
  final dangers = switch (Ritu.of(month)) {
    Ritu.shishir || Ritu.hemant => const [Safety.avalanche],
    Ritu.vasant => const [Safety.avalanche, Safety.river, Safety.lightning],
    Ritu.grishma => const [Safety.lightning, Safety.river],
    Ritu.varsha => const [Safety.flood, Safety.lightning, Safety.river, Safety.leeches],
    Ritu.sharad => const [Safety.river, Safety.lightning],
  };
  return [
    for (final note in dangers) (level: AdvisoryLevel.advisory, title: note.title, body: note.text),
    (level: AdvisoryLevel.info, title: 'In an emergency', body: Safety.call112),
    (
      level: AdvisoryLevel.info,
      title: Safety.leaveNoTrace.first.title,
      body: Safety.leaveNoTrace.first.text,
    ),
  ];
}

/// Who a message is for, in words: "everyone", "members and trek leaders".
String audienceWords(Set<Role> audience) {
  if (audience.isEmpty) return 'everyone';
  final names = [
    for (final role in Role.values)
      if (audience.contains(role))
        switch (role) {
          Role.explorer => 'explorers',
          Role.member => 'members',
          Role.leader => 'trek leaders',
          Role.organiser => 'organisers',
          Role.admin => 'admins',
        },
  ];
  return names.length == 1
      ? names.single
      : '${names.take(names.length - 1).join(', ')} and ${names.last}';
}

/// The audience after a tap on [role]'s stone.
///
/// Empty means everyone, so the first tap narrows it down to that one role, and
/// picking the last missing one or dropping the only one widens it again.
Set<Role> audienceAfter(Set<Role> audience, Role role) {
  final next = audience.contains(role)
      ? audience.where((other) => other != role).toSet()
      : {...audience, role};
  return next.length == Role.values.length ? const {} : next;
}
