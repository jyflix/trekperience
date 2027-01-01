import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/every_page.dart';
import '../support/whole_app.dart';

/// Every page for somebody who has only just signed up: nothing booked, nobody
/// to lead, no trek to sell.
void main() {
  setUpAll(loadFonts);

  for (final role in [Role.explorer, Role.member, Role.leader, Role.organiser]) {
    testUnusual('${role.label}, on the first day', role, (read) {
      final user = read.read(sessionProvider.notifier).signInWithPhone('9812345678', 'Farida Khan');
      read.read(usersProvider.notifier).patch(user.id, (user) => user.copyWith(role: role));
    });
  }
}
