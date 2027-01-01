// The app as it ships, telling the phone's log how it is doing. A release build
// throws away what seems unused and renames the rest, so some faults show in
// nothing else.
//
//   flutter build apk --release -t integration_test/release_main.dart
//
// Its first start wipes what the app has saved and tries everything that leans
// on Android. Any later one only says where it opened and for whom. Each line
// begins with "SHIPPED", and "SHIPPED done" is the last one. `tool/on_android.sh`
// listens.

import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trekperience/app/app.dart';
import 'package:trekperience/app/router.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/reminders/reminders.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/main.dart' as app;

Future<void> main() async {
  _say('starts');
  WidgetsFlutterBinding.ensureInitialized();
  final troubles = <String>{};
  bool note(Object error) {
    if (troubles.add('$error')) _say('FAILED somewhere: $error');
    return true;
  }

  FlutterError.onError = (details) => note(details.exception);
  PlatformDispatcher.instance.onError = (error, _) => note(error);

  final saved = SharedPreferencesAsync();
  final isFirst = await saved.getBool('tried') == null;
  if (isFirst) {
    await saved.clear();
    await saved.setBool('tried', true);
  }
  _say('starts the app, for the ${isFirst ? 'first time' : 'second time'}');
  await app.main();
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  _say('shows something');
  await _wait(8);
  final read = _containerBelow(WidgetsBinding.instance.rootElement!);

  isFirst
      ? await _tryAll(read)
      : _say('opened ${_at(read)} for ${read.read(sessionProvider).userId}');
  _say('done');
}

Future<void> _tryAll(ProviderContainer read) async {
  await _try('start', () async {
    _must(_at(read) == Routes.welcome, 'It opened ${_at(read)}');
    return 'welcomes somebody new';
  });

  await _try('pages', () async {
    read.read(sessionProvider.notifier).signInAs(DemoAccounts.member);
    await _wait(5);
    final pages = [
      Routes.home,
      Routes.explore,
      Routes.trek('brahmatal'),
      Routes.weather('brahmatal'),
      Routes.packing('brahmatal'),
      Routes.trips,
      Routes.pass(read.read(nextTripProvider)!.booking.id),
      Routes.trail,
      Routes.you,
    ];
    for (final page in pages) {
      read.read(routerProvider).go(page);
      await _wait(1);
      _must(_at(read) == page, '$page led to ${_at(read)}');
    }
    return '${pages.length} opened';
  });

  await _try('reminders', () async {
    _must(await read.read(reminderSwitchProvider)(true), 'The phone shows none');
    await _wait(3);
    final wanted = {for (final one in read.read(remindersProvider)) one.title};
    final waiting = await FlutterLocalNotificationsPlugin().pendingNotificationRequests();
    final there = {for (final one in waiting) one.title};
    _must(wanted.isNotEmpty && there.containsAll(wanted), 'Wanted $wanted, there are $there');
    return wanted.join(', ');
  });

  await _try('walk', () async {
    final live = read.read(liveTrekProvider.notifier);
    _must(await live.start('triund'), 'GPS: ${read.read(liveTrekProvider).trouble}');
    for (var i = 0; i < 120 && read.read(liveTrekProvider).km < .02; i++) {
      await _wait(1);
    }
    final walk = read.read(liveTrekProvider);
    _must(walk.km >= .02, 'Only ${walk.km} km, at ${walk.fix?.lat}, ${walk.fix?.lng}');
    // Time to look at its notice.
    _say('walking');
    await _wait(10);
    live.discard();
    return '${(walk.km * 1000).round()} m in ${walk.elapsed.inSeconds} s';
  });

  await _try('forecast', () async {
    var report = await read.refresh(weatherProvider('triund').future);
    for (var i = 0; i < 3 && !(report?.isLive ?? false); i++) {
      // A connection that has just woken up may miss the first call. And the
      // service answers one address only so often a minute.
      await _wait(25);
      report = await read.refresh(weatherProvider('triund').future);
    }
    _must(report?.isLive ?? false, 'None came');
    return '${report!.now.tempC}° at Triund, ${report.days.length} days';
  });

  await _try('torch', () async => await Phone.torch(true) ? 'lit' : 'this phone has none');
  await Phone.torch(false);
}

Future<void> _try(String what, Future<String> Function() step) async {
  try {
    _say('ok $what: ${await step()}');
  } catch (error) {
    _say('FAILED $what: $error');
  }
}

void _must(bool isSo, String otherwise) => isSo ? null : throw StateError(otherwise);

Future<void> _wait(int seconds) => Future<void>.delayed(Duration(seconds: seconds));

String _at(ProviderContainer read) => read.read(routerProvider).state.uri.path;

ProviderContainer _containerBelow(Element top) {
  ProviderContainer? found;
  void look(Element element) => element.widget is TrekperienceApp
      ? found = ProviderScope.containerOf(element, listen: false)
      : element.visitChildren(look);
  look(top);
  return found!;
}

// ignore: avoid_print
void _say(String what) => print('SHIPPED $what');
