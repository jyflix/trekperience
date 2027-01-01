import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../data/catalog/safety_data.dart';
import '../../domain/domain.dart';

/// Papers that count for [role], by the names an admin will read, with what the
/// safety lessons say about a course.
List<({String name, String about})> papersFor(Role role) => role == Role.leader
    ? [
        for (final course in Safety.certifications)
          (name: '${course.name} (${course.short})', about: course.about),
      ]
    : const [
        (name: 'GST registration', about: ''),
        (name: 'State tourism registration', about: ''),
        (name: 'Group accident insurance', about: ''),
      ];

/// What becoming [to] opens and what it closes. Worked out from [RolePolicy],
/// so it cannot promise something the app will refuse.
({List<String> opens, List<String> closes}) roleSwap(Role from, Role to) {
  final before = RolePolicy.grants[from]!, after = RolePolicy.grants[to]!;
  List<String> say(Set<Permission> permissions) => [
    for (final permission in Permission.values)
      if (permissions.contains(permission)) ?_words[permission],
  ];
  return (opens: say(after.difference(before)), closes: say(before.difference(after)));
}

const _words = {
  Permission.bookTreks: 'Book seats on treks',
  Permission.trackTreks: 'Record your walks',
  Permission.postStories: 'Post at the campfire',
  Permission.reviewTreks: 'Review treks',
  Permission.reportTrail: 'Report trail conditions',
  Permission.splitExpenses: 'Split costs with a group',
  Permission.viewRoster: 'See who is on your batches, and their health notes',
  Permission.checkInTrekkers: 'Check people in and count heads',
  Permission.logHealth: 'Do the health rounds at camp',
  Permission.briefBatch: 'Brief the batch before it starts',
  Permission.handleBatchIncidents: 'Answer when someone raises an SOS',
  Permission.manageBatches: 'Open batches and set their price',
  Permission.submitTreks: 'List treks of your own',
  Permission.assignLeaders: 'Put a leader in charge of each batch',
  Permission.manageBookings: 'Handle bookings and refunds',
  Permission.viewRevenue: 'See what comes in',
};

/// What changes with the role, both ways: nobody should find out afterwards
/// that an organiser cannot book.
class RoleOffer extends StatelessWidget {
  const RoleOffer({required this.from, required this.to, super.key});

  final Role from, to;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final swap = roleSwap(from, to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final what in swap.opens) _Change(what, icon: Icons.add_rounded, color: c.good),
        if (swap.closes.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('With this account you could no longer', style: Type.bodyStrong.ink(context)),
          const SizedBox(height: 6),
          for (final what in swap.closes) _Change(what, icon: Icons.remove_rounded, color: c.warn),
        ],
      ],
    );
  }
}

class _Change extends StatelessWidget {
  const _Change(this.text, {required this.icon, required this.color});

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 21, color: color),
        ),
        const SizedBox(width: 11),
        Expanded(child: Text(text, style: Type.body.ink(context))),
      ],
    ),
  );
}
