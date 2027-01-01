import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/ui/layout.dart';
import '../../data/store/journal.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// Takes [log] out of the journal, with a few seconds to think again. False
/// when the store said no.
bool takeOut(BuildContext context, WidgetRef ref, TrekLog log, String name) {
  // The page is gone by the time they tap Undo.
  final store = ProviderScope.containerOf(context, listen: false);
  if (!attemptDo(context, () => ref.read(journalProvider.notifier).remove(log.id))) return false;
  showToast(
    context,
    '$name is out of your journal.',
    icon: Icons.delete_outline_rounded,
    action: 'Undo',
    onAction: () => putBack(store, log),
  );
  return true;
}

/// Puts back an entry exactly as it was. Recording it pays its XP a second
/// time, so that is taken off again.
void putBack(ProviderContainer store, TrekLog log) {
  if (store.read(journalProvider).any((other) => other.id == log.id)) return;
  store.read(journalProvider.notifier).record(log);
  store.read(usersProvider.notifier).award(log.userId, -Xp.forLog(log));
}
