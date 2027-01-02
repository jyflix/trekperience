import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/ui/layout.dart';
import '../../data/store/journal.dart';
import '../../domain/domain.dart';

/// Takes [log] out of the journal, with a few seconds to think again. False
/// when the store said no.
bool takeOut(BuildContext context, WidgetRef ref, TrekLog log, String name) {
  if (!attemptDo(context, () => ref.read(journalProvider.notifier).remove(log.id))) return false;
  showToast(
    context,
    '$name is out of your journal.',
    icon: Icons.delete_outline_rounded,
    action: 'Undo',
    onAction: undoing(context, (store) => store.read(journalProvider.notifier).restore(log)),
  );
  return true;
}
