import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../app/tabs.dart';
import '../data/store/users.dart';
import '../domain/role.dart';
import 'asks_first.dart';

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
  if (isTab) return openTab(router, path);
  // The tab of another role opens as a page. It may be what is on top already.
  final visit = Tabs.openToVisit.contains(path) ? Routes.visit(path) : null;
  if (visit == null || router.state.uri.path != visit) router.push(visit ?? path).ignore();
}

/// Switches to the tab at [path], which closes every page. One that would lose
/// something asks them first, as if they had gone back.
void openTab(GoRouter router, String path) {
  if (AsksFirst.holdsBack(() => openTab(router, path))) return;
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
