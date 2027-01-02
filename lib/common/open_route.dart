import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../app/tabs.dart';
import '../data/store/users.dart';
import '../domain/role.dart';

/// Opens a path that is only known at run time, such as a notice's: switches to
/// it when it is one of this person's tabs, and otherwise puts it on top.
void openRoute(BuildContext context, String path) => openPath(
  GoRouter.of(context),
  ProviderScope.containerOf(context, listen: false).read(roleProvider),
  path,
);

/// The same from outside the pages: a shortcut, a reminder.
void openPath(GoRouter router, Role? role, String path) {
  final isTab = role != null && Tabs.of(role).any((tab) => tab.path == path);
  if (!isTab) {
    // As the tab of another role it may be what is on top already.
    if (router.state.uri.path != Routes.visit(path)) router.push(path).ignore();
    return;
  }
  router.go(path);
  // All tabs are one page, and a sheet that was open over another tab would lie
  // over this one.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    router.routerDelegate.navigatorKey.currentState?.popUntil((top) => top is! PopupRoute);
  });
}

/// A way to open things that outlives the page [context] belongs to. A toast
/// stays up when somebody goes back, and its button still has to work.
BuildContext aboveThePages(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).context;

/// Leaves the page on top for the booking of the trek with [trekId]. Whoever was
/// sent away by the booking itself is back on it then, and does not get a second
/// one.
void goOnToBooking(GoRouter router, String trekId) {
  final booking = Routes.book(trekId);
  if (router.canPop()) router.pop();
  if (router.state.uri.path != booking) router.push(booking).ignore();
}
