import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/whole_app.dart';

// Run with: flutter test test/shots/app_shot.dart
// One good picture of every screen, as the app shows it on a phone, to
// build/shots/app_*.png. The README takes its pictures from here.

/// Pictures by their name, each with the path it is taken at.
typedef Album = Map<String, String>;

const Album _finding = {
  'explore': Routes.explore,
  'season': Routes.season,
  'long_weekends': Routes.longWeekends,
  'saved': Routes.saved,
  'match': Routes.match,
};

final Album _going = {
  'home': Routes.home,
  'trek': Routes.trek('brahmatal'),
  'route': Routes.route('brahmatal'),
  'weather': Routes.weather('brahmatal'),
  'compare': Routes.compare('goechala', 'sandakphu'),
  'book': Routes.book('gokarna-coast'),
  'trips': Routes.trips,
  'pass': Routes.pass('bk-6'),
  'split': Routes.split('bk-6'),
  'room': Routes.room('ba-brahmatal-20270115'),
  'prepare': Routes.prepare,
  'packing': Routes.packing('brahmatal'),
  'permits': Routes.permits('brahmatal'),
  'training': Routes.training,
  'learn': Routes.learn,
  'lesson': Routes.lesson('packing-a-rucksack'),
  'sos': Routes.sos,
  'altitude_check': Routes.altitudeCheck,
  'lantern': Routes.lantern,
  'compass': Routes.compass,
  'helplines': Routes.helplines,
};

final Album _belonging = {
  'campfire': Routes.campfire,
  'post': Routes.post('po-packing'),
  'buddies': Routes.buddies,
  'compose': Routes.compose,
  'you': Routes.you,
  'passport': Routes.passport,
  'journal': Routes.journal,
  'journal_entry': Routes.journalEntry('lg-ananya-1'),
  'certificate': Routes.certificate('lg-ananya-1'),
  'recap': Routes.recap('lg-ananya-1'),
  'edit_profile': Routes.editProfile,
  'apply': Routes.apply,
  'notifications': Routes.notifications,
  'settings': Routes.settings,
  'credits': Routes.credits,
};

const _out = 'ba-brahmatal-20270108';

final Album _leading = {
  'leader_home': Routes.home,
  'roster': Routes.roster,
  'field': Routes.field,
  'incidents': Routes.incidents,
  'scan': Routes.scan,
  'health': Routes.health(_out),
  'headcount': Routes.headcount(_out),
  'briefing': Routes.briefing(_out),
  'incident': Routes.incident('in-batch'),
};

final Album _organising = {
  'organiser_home': Routes.home,
  'batches': Routes.batches,
  'desk': Routes.desk,
  'catalogue': Routes.catalogue,
  'new_batch': Routes.newBatch,
  'edit_batch': Routes.editBatch('ba-brahmatal-20270115'),
  'studio': Routes.studio,
  'assign': Routes.assign,
  'payouts': Routes.payouts,
};

final Album _deciding = {
  'admin_home': Routes.home,
  'approvals': Routes.approvals,
  'safety': Routes.safety,
  'people': Routes.people,
  'person': Routes.person('u-stanzin'),
  'moderation': Routes.moderation,
  'broadcast': Routes.broadcast,
  'controls': Routes.controls,
  'audit': Routes.audit,
};

void main() {
  setUpAll(loadFonts);

  for (final (what, role, album) in [
    ('finding a trek', Role.member, _finding),
    ('going on it', Role.member, _going),
    ('belonging', Role.member, _belonging),
    ('leading', Role.leader, _leading),
    ('organising', Role.organiser, _organising),
    ('deciding', Role.admin, _deciding),
  ]) {
    for (final MapEntry(key: name, value: path) in album.entries) {
      testWidgets('$what, $name', (tester) async {
        final app = await WholeApp.start(tester, as: accountOf(role));
        await _open(app, role, path);
        // The name is written by hand, and the ink takes its time.
        if (name == 'certificate') await letSettle(tester, 6);
        await shoot(tester, 'app_$name');
      });
    }
  }

  testWidgets('arriving', (tester) async {
    final app = await WholeApp.start(tester);
    await letSettle(tester, 4);
    await shoot(tester, 'app_welcome');
    app.container.read(sessionProvider.notifier).finishWelcome();
    await app.go(Routes.signIn, 3);
    await shoot(tester, 'app_sign_in');
    app.signInAs(accountOf(Role.explorer));
    await app.go(Routes.home, 3);
    await shoot(tester, 'app_explorer_home');
    await _open(app, Role.explorer, Routes.trailReady);
    await shoot(tester, 'app_trail_ready');
    await _open(app, Role.explorer, Routes.roleArrival);
    await shoot(tester, 'app_role_arrival');
  });

  testWidgets('walking', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(Role.member));
    await app.go(Routes.trail, 3);
    await shoot(tester, 'app_trail');
    final live = app.container.read(liveTrekProvider.notifier);
    await live.start('brahmatal', simulated: true);
    await letSettle(tester, 20);
    await shoot(tester, 'app_trail_walking');
    live.discard();
    await letSettle(tester);
  });

  testWidgets('the night sky', (tester) async {
    final app = await WholeApp.start(
      tester,
      as: accountOf(Role.member),
      clock: () => DateTime(2027, 1, 9, 19, 45),
    );
    await _open(app, Role.member, Routes.sky('brahmatal'));
    await shoot(tester, 'app_sky');
  });
}

/// Opens [path] the way a tap would: on top of home, unless it is a tab.
Future<void> _open(WholeApp app, Role role, String path) async {
  if (Tabs.of(role).any((tab) => tab.path == path)) return app.go(path, 4);
  await app.go(Routes.home);
  app.router.push(path);
  await letSettle(app.tester, 4);
}
