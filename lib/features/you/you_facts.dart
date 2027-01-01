import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/batches.dart';
import '../../data/store/journal.dart';
import '../../data/store/prepare.dart';
import '../../data/store/revenue.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// The numbers on the back of your milestone: what you have walked, or what
/// you look after. Each is a word and a figure.
final youFactsProvider = Provider<List<(String, String)>>((ref) {
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];
  final feet = ref.watch(settingsProvider.select((settings) => settings.feet));

  List<(String, String)> walked() {
    final totals = ref.watch(passportProvider).totals;
    return [
      ('Highest', Format.altitude(totals.highestM, feet: feet)),
      ('Walked', Format.km(totals.km.round())),
      ('Treks', Format.count(totals.treks)),
    ];
  }

  switch (me.role) {
    case Role.explorer:
      return [
        ('Steps done', '${TrailReady.of(me).done} of 4'),
        ('Lessons', Format.count(ref.watch(learnProvider).length)),
        ('Saved', Format.count(ref.watch(savedTreksProvider).length)),
      ];
    case Role.member:
      return [...walked(), ('Nights', Format.count(ref.watch(passportProvider).totals.nights))];
    case Role.leader:
      final led = ref
          .watch(myBatchesProvider)
          .where((batch) => batch.leaderId == me.id && batch.status == BatchStatus.completed);
      return [...walked(), ('Batches led', Format.count(led.length))];
    case Role.organiser:
      final books = ref.watch(booksProvider);
      final people = books.bookings
          .where((booking) => !booking.isCancelled)
          .fold(0, (sum, booking) => sum + booking.heads);
      return [
        ('Batches', Format.count(books.batches.length)),
        ('Treks', Format.count({for (final batch in books.batches) batch.trekId}.length)),
        ('Booked', Format.plural(people, 'seat')),
      ];
    case Role.admin:
      final decided = ref
          .watch(approvalsProvider)
          .where((approval) => approval.decidedById == me.id);
      return [
        ('People', Format.count(ref.watch(usersProvider).length)),
        ('To decide', Format.count(ref.watch(pendingApprovalsProvider).length)),
        ('Decided', Format.count(decided.length)),
      ];
  }
});
