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
    required this.named,
    required this.onFound,
    super.key,
  });

  final RosterEntry entry;
  final DateTime now;

  /// False when the page has just said who it is.
  final bool named;
  final VoidCallback onFound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = entry.participant, last = entry.latest;
    final booker = ref.watch(userByIdProvider(entry.booking.userId));
    final first = person.name.split(' ').first;
    // Friends often share the number of whoever booked.
    final own = person.phone.isNotEmpty && (person.isSelf || person.phone != booker?.phone);
    final number = person.phone.isNotEmpty ? person.phone : booker?.phone ?? '';
    final reached = own || booker == null ? first : booker.firstName;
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
                'Not measured on this trek yet'
              else
                'You checked them ${Format.ago(last.at, now)} at ${ref.altitude(last.altitudeM)}',
              if (!own && booker != null) 'booked by ${booker.name}',
            ].join(', '),
            style: Type.small.soft(context),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final buttons = [
                if (number.isNotEmpty)
                  QuietButton(
                    label: 'Call $reached',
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
              // Large letters need the whole width for a name.
              return MediaQuery.textScalerOf(context).scale(1) > 1.3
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
