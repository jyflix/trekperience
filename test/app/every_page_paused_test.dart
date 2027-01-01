import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/every_page.dart';
import '../support/whole_app.dart';

/// Every page while an account, or the app itself, is paused.
void main() {
  setUpAll(loadFonts);

  testUnusual(
    'Member, whose account is paused',
    Role.member,
    (read) => read.read(sessionProvider.notifier).signInAs('u-pankaj'),
  );

  for (final role in [Role.leader, Role.organiser]) {
    testUnusual('${role.label}, whose account is paused', role, (read) {
      final session = read.read(sessionProvider.notifier)..signInAs(DemoAccounts.admin);
      read.read(usersProvider.notifier).setSuspended(accountOf(role), true, reason: 'A trial');
      session
        ..signOut()
        ..signInAs(accountOf(role));
    });
  }

  for (final role in [Role.explorer, Role.member]) {
    testUnusual('${role.label}, while the app is closed', role, (read) {
      _close(read);
      read.read(sessionProvider.notifier).signInAs(accountOf(role));
    });
  }

  testWidgets('nobody new can sign up while sign-ups are off', (tester) async {
    final app = await WholeApp.start(tester);
    _close(app.container);
    await walkPages(app, const [Routes.signIn]);
  });
}

/// Everything an admin can switch off is off, and nobody is signed in.
void _close(ProviderContainer read) {
  final session = read.read(sessionProvider.notifier)..signInAs(DemoAccounts.admin);
  final flags = read.read(flagsProvider);
  read
      .read(flagsProvider.notifier)
      .set(flags.copyWith(bookingOpen: false, campfireOpen: false, newSignups: false));
  session.signOut();
}
