import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/roster.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';

/// What was noted, in the place of the switch.
class HeadcountResult extends StatelessWidget {
  const HeadcountResult({required this.count, required this.missing, required this.now, super.key});

  final Headcount count;
  final List<RosterEntry> missing;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          missing.isEmpty
              ? 'Everyone is here'
              : '${nameList([for (final entry in missing) entry.participant.name.split(' ').first])}'
                    ' ${missing.length == 1 ? 'is' : 'are'} missing',
          style: Type.display.ink(context),
        ),
        const SizedBox(height: 4),
        Text(
          'Noted ${count.at.isSameDay(now) ? '' : 'on ${Format.day(count.at)} '}at '
          '${Format.time(count.at)}. The safety desk sees it on this phone: nothing is '
          'sent in this demo.',
          style: Type.small.soft(context),
        ),
      ],
    ),
  );
}

/// They are back, and others may still be looking for them.
class StillSearching extends StatelessWidget {
  const StillSearching(this.found, {required this.onClose, super.key});

  /// Who the call was about. Empty when it does not say.
  final List<RosterEntry> found;

  /// Null when the button at the bottom does it.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final who = [for (final entry in found) entry.participant.name.split(' ').first];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'The call ${who.isEmpty ? 'for somebody who was lost' : 'about ${nameList(who)}'} is '
            'still open. Close it too, so that nobody goes on looking.',
            style: Type.body.ink(context),
          ),
          if (onClose != null) ...[
            const SizedBox(height: 10),
            QuietButton(
              label: who.isEmpty ? 'Close the call' : 'Close the call about ${nameList(who)}',
              icon: Icons.flag_rounded,
              onPressed: onClose,
            ),
          ],
        ],
      ),
    );
  }
}
