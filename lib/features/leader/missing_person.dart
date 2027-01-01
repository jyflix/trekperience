import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/roster.dart';
import '../../data/store/users.dart';

/// Somebody who did not answer the count: when they were surely there, a way to
/// ring them, and a button for the moment they come round the corner.
class MissingPerson extends ConsumerWidget {
  const MissingPerson({
    required this.entry,
    required this.now,
    required this.bookerIsHere,
    required this.named,
    required this.onFound,
    super.key,
  });

  final RosterEntry entry;
  final DateTime now;

  /// Whoever booked for them was seen in this count. They stand next to the
  /// leader, so there is nobody to ring.
  final bool bookerIsHere;

  /// False when the page has just said who it is.
  final bool named;
  final VoidCallback onFound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = entry.participant, last = entry.latest;
    final booker = ref.watch(userByIdProvider(entry.booking.userId));
    final first = person.name.split(' ').first;
    final friend = person.isSelf ? null : booker;
    // They themselves first, then whoever booked for them. Friends often share
    // one number, and it rings with the one who booked.
    final calls = [
      if (person.phone.isNotEmpty && person.phone != friend?.phone) (first, person.phone),
      if (friend != null && !bookerIsHere && friend.phone.isNotEmpty)
        (friend.firstName, friend.phone),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (named) ...[
            Text(person.name, style: Type.heading.ink(context)),
            const SizedBox(height: 3),
          ],
          Text(
            [
              if (last == null)
                'Not measured on this trek yet.'
              else
                'You checked them ${Format.ago(last.at, now)} at ${ref.altitude(last.altitudeM)}.',
              if (friend != null)
                bookerIsHere
                    ? '${friend.name} booked for them and is here. Ask ${friend.firstName}.'
                    : '${friend.name} booked for them.',
            ].join(' '),
            style: Type.small.soft(context),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final buttons = [
                for (final (name, number) in calls)
                  QuietButton(
                    label: 'Call $name',
                    icon: Icons.call_rounded,
                    expand: true,
                    onPressed: () => Outside.call(context, number),
                  ),
                QuietButton(
                  label: 'Found',
                  icon: Icons.check_rounded,
                  expand: true,
                  onPressed: onFound,
                ),
              ];
              // Large letters need the whole width for a name, and so do three.
              return buttons.length > 2 || MediaQuery.textScalerOf(context).scale(1) > 1.3
                  ? Column(spacing: 8, children: buttons)
                  : Row(
                      spacing: 10,
                      children: [for (final button in buttons) Expanded(child: button)],
                    );
            },
          ),
        ],
      ),
    );
  }
}
