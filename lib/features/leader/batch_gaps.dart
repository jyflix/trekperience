import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/roster.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// What nobody has told the leader of a batch yet, each as a sentence.
///
/// Emergency contact, health declaration and photo ID belong to the account
/// that booked; friends on the same booking are the booker's to answer for.
final batchGapsProvider = Provider.family<List<String>, String>((ref, batchId) {
  final batch = ref.watch(batchByIdProvider(batchId));
  if (batch == null) return const [];
  final roster = ref.watch(rosterProvider(batchId));
  final bookers = {
    for (final entry in roster)
      entry.booking.userId: ref.watch(userByIdProvider(entry.booking.userId)),
  }.values.nonNulls;
  List<String> without(bool Function(TrailReady ready) step) => [
    for (final user in bookers)
      if (!step(TrailReady.of(user))) user.firstName,
  ];
  final organiser = ref.watch(userByIdProvider(batch.organiserId))?.firstName;
  return [
    if (without((ready) => ready.emergency) case final who when who.isNotEmpty)
      'No emergency contact from ${nameList(who)}.',
    if (without((ready) => ready.health) case final who when who.isNotEmpty)
      'Health declaration not signed by ${nameList(who)}.',
    if (without((ready) => ready.id) case final who when who.isNotEmpty)
      'No photo ID named by ${nameList(who)}.',
    if ([
          for (final entry in roster)
            if ((entry.participant.bloodGroup ?? '').isEmpty) _first(entry.participant.name),
        ]
        case final who when who.isNotEmpty)
      'Blood group not known for ${nameList(who)}.',
    if (batch.offlineSeats > 0)
      '${Format.plural(batch.offlineSeats, 'seat was', 'seats were')} sold outside the app. '
          '${organiser ?? 'The organiser'} has those names.',
  ];
});

/// "Imran", "Imran and Rahul", "Imran, Rahul and 2 more".
String nameList(List<String> names) => switch (names) {
  [] => 'nobody',
  [final one] => one,
  [final one, final two] => '$one and $two',
  [final one, final two, final three] => '$one, $two and $three',
  [final one, final two, ...final rest] => '$one, $two and ${rest.length} more',
};

String _first(String name) => name.split(' ').first;
