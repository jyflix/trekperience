import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../app/tabs.dart';
import '../data/store/users.dart';

/// Opens a path that is only known at run time, such as a notice's: switches to
/// it when it is one of this person's tabs, and otherwise puts it on top.
void openRoute(BuildContext context, String path) {
  final role = ProviderScope.containerOf(context, listen: false).read(roleProvider);
  final isTab = Tabs.of(role).any((tab) => tab.path == path);
  isTab ? context.go(path) : context.push(path);
}

/// A way to open things that outlives the page [context] belongs to. A toast
/// stays up when somebody goes back, and its button still has to work.
BuildContext aboveThePages(BuildContext context) =>
    GoRouter.of(context).routerDelegate.navigatorKey.currentContext!;

/// Leaves the page on top for the booking of the trek with [trekId]. Whoever was
/// sent away by the booking itself is back on it then, and does not get a second
/// one.
void goOnToBooking(GoRouter router, String trekId) {
  final booking = Routes.book(trekId);
  if (router.canPop()) router.pop();
  if (router.state.uri.path != booking) router.push(booking).ignore();
}
