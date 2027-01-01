import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui/layout.dart';
import '../data/reminders/reminder_board.dart';
import '../data/store/settings.dart';

/// Lets the phone say when a trip comes up. Switching it on is also the moment
/// the phone asks whether it may.
class ReminderRow extends ConsumerWidget {
  const ReminderRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider.select((settings) => settings.reminders));
    Future<void> turn(bool on) async {
      final may = await ref.read(reminderSwitchProvider)(on);
      if (!may && context.mounted) {
        showToast(
          context,
          'Notifications are off for this app. You can allow them in the phone’s settings.',
        );
      }
    }

    return MergeSemantics(
      child: TrailRow(
        icon: on ? Icons.notifications_active_outlined : Icons.notifications_none_rounded,
        title: 'Remind me of trips',
        detail: 'A week before you leave, and the evening before. Works without internet.',
        trailing: Switch(value: on, onChanged: turn),
        onTap: () => turn(!on),
      ),
    );
  }
}
