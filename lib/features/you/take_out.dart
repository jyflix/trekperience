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

/// Puts back an entry exactly as it was. Undo stays up while the phone changes
/// hands; then there is nobody left to put it back for.
void putBack(ProviderContainer store, TrekLog log) {
  if (store.read(currentUserProvider)?.id != log.userId) return;
  store.read(journalProvider.notifier).restore(log);
}
