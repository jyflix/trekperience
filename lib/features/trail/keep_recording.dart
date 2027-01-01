import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/phone/phone.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/store/journal.dart';

/// Whether they have ever brought a recorded walk home, and so know how it is
/// done.
final hasRecordedProvider = Provider<bool>(
  (ref) => ref.watch(myLogsProvider).any((log) => log.viaLive && !log.simulated),
);

/// What ends a recording without a word, said before the first one: the phone
/// stops listening for the GPS together with the app.
class KeepRecording extends ConsumerWidget {
  const KeepRecording({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(hasRecordedProvider)) return const SizedBox.shrink();
    final saves = Phone.hasBatterySettings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              'While a walk is recorded, leave the app open in the background: clearing it stops '
                  'the recording.',
              if (saves) 'Some phones also stop it to save battery.',
            ].join(' '),
            style: Type.small.soft(context),
          ),
          if (saves) ...[
            const SizedBox(height: 10),
            const QuietButton(
              label: 'Battery settings',
              icon: Icons.battery_saver_rounded,
              onPressed: Phone.openBatterySettings,
            ),
          ],
        ],
      ),
    );
  }
}
