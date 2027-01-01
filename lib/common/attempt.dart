import 'package:material_ui/material_ui.dart';

import '../core/ui/layout.dart';
import '../data/store/guard.dart';
import '../domain/domain.dart';

/// Runs a store action. If the store says no, shows its reason and returns
/// null, so a screen can write `if (attempt(...) == null) return;`.
T? attempt<T extends Object>(BuildContext context, T Function() action) {
  try {
    return action();
  } on StoreRefusal catch (refusal) {
    showToast(context, refusal.message, icon: Icons.info_outline_rounded);
  } on PermissionDenied catch (denied) {
    showToast(
      context,
      'That is not something ${denied.role.label.toLowerCase()}s can do.',
      icon: Icons.lock_outline_rounded,
    );
  }
  return null;
}

/// [attempt] for actions that return nothing. True when it went through.
bool attemptDo(BuildContext context, void Function() action) =>
    attempt<bool>(context, () {
      action();
      return true;
    }) ??
    false;
