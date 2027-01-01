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
    showToast(context, deniedWords(denied), icon: Icons.lock_outline_rounded);
  }
  return null;
}

/// Why somebody's role stands in the way, in words for them.
String deniedWords(PermissionDenied denied) =>
    'That is not something ${denied.role.label.toLowerCase()}s can do.';

/// [attempt] for actions that return nothing. True when it went through.
bool attemptDo(BuildContext context, void Function() action) =>
    attempt<bool>(context, () {
      action();
      return true;
    }) ??
    false;

/// Runs a store action and returns why the store said no, or null when it went
/// through. For a sheet, which would hide the message [attempt] shows.
String? refusalOf(void Function() action) {
  try {
    action();
  } on StoreRefusal catch (refusal) {
    return refusal.message;
  } on PermissionDenied catch (denied) {
    return deniedWords(denied);
  }
  return null;
}
