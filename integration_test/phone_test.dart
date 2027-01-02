// The whole app on a real phone, or on an emulator: whether it starts, whether
// every page opens for everybody, and what only a phone can answer, like where
// it is and when to remind somebody.
//
//   flutter drive -d <device> --driver test_driver/phone.dart \
//       --target integration_test/phone_test.dart
//
// Mind that it starts from nothing: whatever the app has saved on that phone is
// gone afterwards. `.github/workflows/phone.yml` runs it on an emulator and on
// a simulator.

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trekperience/app/app.dart';
import 'package:trekperience/app/router.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/live/live_trek.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/reminders/reminders.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/weather/open_meteo.dart';
import 'package:trekperience/data/weather/weather.dart';
import 'package:trekperience/data/weather/weather_provider.dart';
import 'package:trekperience/domain/role.dart';
import 'package:trekperience/main.dart' as app;

import '../test/support/every_page.dart';
import '../test/support/hand.dart' show pageOnTop;
import '../test/support/whole_app.dart' show accountOf;

/// `--dart-define=WALKS=true` when somebody walks about with the phone.
const _walks = bool.fromEnvironment('WALKS');

/// `--dart-define=HEIGHT=1840` when it is known how high above the sea that is.
const _height = int.fromEnvironment('HEIGHT');

/// `--dart-define=REMINDS=true` when it has been told to let reminders through.
/// Otherwise it asks, and waits for a finger.
const _reminds = bool.fromEnvironment('REMINDS');

/// `--dart-define=SLOW=true` where no graphics card helps. Every frame takes long
/// there, so only the pages of a member move.
const _slow = bool.fromEnvironment('SLOW');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final notes = <String>[], pictures = <String, String>{};
  binding.reportData = {'notes': notes, 'pictures': pictures};

  /// One story with the app freshly started, and nothing may go wrong in it.
  void story(
    String name,
    Future<void> Function(_Phone phone) story, {
    String? as,
    bool skip = false,
  }) => testWidgets(
    name,
    (tester) async {
      final phone = _Phone(tester);
      final report = FlutterError.onError;
      FlutterError.onError = (details) => phone.wentWrong(details.exception);
      try {
        await phone.start(as: as);
        await story(phone);
      } finally {
        FlutterError.onError = report;
      }
      expect(phone.troubles, isEmpty);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 20)),
  );

  setUpAll(() async {
    await SharedPreferencesAsync().clear();
    // An iPhone simulator switches on what a screen reader needs, but only once the
    // app is in front. A story that has begun by then would be blamed for it.
    final waits = Stopwatch()..start();
    while (defaultTargetPlatform == TargetPlatform.iOS &&
        !binding.platformDispatcher.semanticsEnabled &&
        waits.elapsed < const Duration(seconds: 10)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });

  story('starts, and welcomes somebody new', (phone) async {
    await phone.waitFor('the welcome', () => phone.at == Routes.welcome);
    pictures['welcome'] = base64Encode((await phone.look()).png);
  });

  for (final role in Role.values) {
    story('opens every page, ${role.name}', as: accountOf(role), (phone) async {
      if (_slow) {
        phone.read
            .read(settingsProvider.notifier)
            .change((settings) => settings.copyWith(reduceMotion: role != Role.member));
      }
      final watch = Stopwatch()..start();
      final tabs = tabsFor(role), paths = [...tabs, ...pagesFor(phone.read, role)];
      final all = <double>[], slowest = <({String path, double ms})>[];
      await phone.drawn();
      for (final path in paths) {
        // So that the log of a run that never ends says how far it came.
        debugPrint('${watch.elapsed.inSeconds} s: ${role.name} $path');
        await phone.go(path);
        final seen = await phone.look();
        if (seen.colours < 12) phone.wentWrong('Only ${seen.colours} colours');
        // Enough to see how the app looks there, and not so many that the phone
        // has trouble handing them over.
        if (tabs.contains(path) || role == Role.member) {
          pictures['${role.name}$path'] = base64Encode(seen.png);
        }
        await phone.scrollDown();
        final drawn = await phone.drawn();
        all.addAll(drawn);
        slowest.add((path: path, ms: _nineInTen(drawn)));
      }
      slowest.sort((a, b) => b.ms.compareTo(a.ms));
      notes.add('${role.name}: ${paths.length} pages in ${watch.elapsed.inSeconds} s');
      // Without a graphics card the times say nothing about a phone.
      if (!_slow) {
        notes.add(
          'Nine frames in ten are drawn within ${_nineInTen(all)} ms. Slowest: '
          '${slowest.take(6).map((one) => '${one.path} ${one.ms}').join(', ')}',
        );
      }
    });
  }

  story('remembers who was signed in', as: DemoAccounts.leader, (phone) async {
    await phone.tester.pumpWidget(const SizedBox());
    await phone.start();
    expect(phone.read.read(sessionProvider).userId, DemoAccounts.leader);
    await phone.waitFor('home', () => phone.at == Routes.home);
  });

  story('has an answer to everything written for it by hand', (phone) async {
    // Each of these throws when nobody answers.
    Future<T?> ask<T>(String what, [Object? value]) => Phone.channel.invokeMethod<T>(what, value);
    expect(await ask<int>('quarterTurns'), inInclusiveRange(0, 3));
    final lit = await ask<bool>('torch', true);
    await ask<bool>('torch', false);
    await ask<void>('keepAwake', true);
    await ask<void>('keepAwake', false);
    await ask<void>('brightness', .8);
    await ask<void>('brightness');
    notes.add('Torch: ${lit! ? 'lit' : 'none'}');
  });

  story('gets a forecast', as: DemoAccounts.member, (phone) async {
    WeatherReport? report;
    // The service answers one address only so often a minute, and the machines at
    // GitHub share theirs.
    for (var i = 0; i < 4 && !(report?.isLive ?? false); i++) {
      if (i > 0) await phone.tester.pump(const Duration(seconds: 25));
      report = await phone.read.refresh(weatherProvider('triund').future);
    }
    notes.add(
      'Triund now: ${report?.now.tempC}° ${report?.now.kind.name}, ${report?.days.length} days, '
      '${report?.source.name}',
    );
    if (!(report?.isLive ?? false)) fail(await _whyNoForecast());
  });

  story('puts up reminders', as: DemoAccounts.member, skip: !_reminds, (phone) async {
    expect(await phone.read.read(reminderSwitchProvider)(true), isTrue);
    final wanted = [for (final one in phone.read.read(remindersProvider)) one.title];
    await phone.tester.pump(const Duration(seconds: 3));
    final waiting = await FlutterLocalNotificationsPlugin().pendingNotificationRequests();
    notes.add('Reminders: ${phone.read.read(remindersProvider).join('; ')}');
    expect(wanted, isNotEmpty);
    expect([for (final one in waiting) one.title], unorderedEquals(wanted));
  });

  story('follows a walk', as: DemoAccounts.member, skip: !_walks, (phone) async {
    final live = phone.read.read(liveTrekProvider.notifier);
    LiveTrek walk() => phone.read.read(liveTrekProvider);
    expect(await live.start('triund'), isTrue, reason: 'GPS: ${walk().trouble}');
    await phone.go(Routes.trail);
    await phone.waitFor('30 m on foot', () => walk().km > .03, seconds: 120);
    pictures['trail'] = base64Encode((await phone.look()).png);
    notes.add(
      'Walk: ${(walk().km * 1000).round()} m in ${walk().elapsed.inSeconds} s, at '
      '${walk().fix?.lat}, ${walk().fix?.lng}, ${walk().fix?.altitudeM} m high, '
      '± ${walk().fix?.accuracyM} m',
    );
    if (_height > 0) expect(walk().fix?.altitudeM, closeTo(_height, 5));
    live.discard();
  });
}

/// What the service says to a phone that gets no forecast.
Future<String> _whyNoForecast() async {
  final triund = catalogTreks.firstWhere((trek) => trek.id == 'triund');
  try {
    final answer = await http
        .get(OpenMeteoClient.uriFor(triund.high))
        .timeout(const Duration(seconds: 20));
    final said = answer.body.length > 300 ? answer.body.substring(0, 300) : answer.body;
    return 'No live forecast. Asked directly, it answers ${answer.statusCode}: $said';
  } catch (error) {
    return 'No live forecast. Asked directly, it does not answer: $error';
  }
}

double _nineInTen(List<double> times) {
  final sorted = [...times]..sort();
  return sorted.isEmpty ? 0 : (sorted[(sorted.length * .9).floor()] * 10).round() / 10;
}

/// The app as it runs on this phone.
class _Phone {
  _Phone(this.tester) {
    SchedulerBinding.instance.addTimingsCallback(_note);
    addTearDown(() => SchedulerBinding.instance.removeTimingsCallback(_note));
  }

  final WidgetTester tester;
  late ProviderContainer read;

  /// What went wrong, and on which page.
  final troubles = <String>{};

  GoRouter get router => read.read(routerProvider);
  String get at => router.state.uri.path;

  final _drawn = <double>[];
  void _note(List<ui.FrameTiming> frames) =>
      _drawn.addAll([for (final one in frames) one.rasterDuration.inMicroseconds / 1000]);

  /// How many milliseconds it took to draw each frame since the last call. They
  /// come in lots, ten times a second.
  Future<List<double>> drawn() async {
    await tester.pump(const Duration(milliseconds: 150));
    final drawn = [..._drawn];
    _drawn.clear();
    return drawn;
  }

  void wentWrong(Object error) => troubles.add('$_where: ${'$error'.split('\n').first}');
  String _where = 'start';

  /// Starts the app as a tap on its icon would, and signs somebody in.
  Future<void> start({String? as}) async {
    // Errors that nobody waits for end up in the zone.
    await runZonedGuarded(app.main, (error, _) => wentWrong(error));
    await tester.pump(const Duration(seconds: 1));
    final top = tester.element(find.byType(TrekperienceApp));
    read = ProviderScope.containerOf(top, listen: false);
    if (as == null) return;
    read.read(sessionProvider.notifier).signInAs(as);
    // Until the mark is painted and home is there.
    await tester.pump(const Duration(seconds: 4));
  }

  Future<void> go(String path) async {
    _where = path;
    router.go(path);
    await tester.pump(const Duration(milliseconds: 900));
  }

  Future<void> scrollDown() async {
    final page = pageOnTop(tester);
    if (page == null) return;
    await page.animateTo(
      page.maxScrollExtent,
      duration: const Duration(milliseconds: 400),
      curve: Motion.ascend,
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> waitFor(String what, bool Function() isThere, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 4; i++) {
      if (isThere()) return;
      await tester.pump(const Duration(milliseconds: 250));
    }
    fail('Waited $seconds s for $what, at $at');
  }

  /// What is on the screen now, drawn by the phone itself.
  Future<({Uint8List png, int colours})> look() async {
    final view = tester.binding.renderViews.first;
    final ratio = view.flutterView.devicePixelRatio;
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      Offset.zero & view.size * ratio,
      pixelRatio: 1 / ratio,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final pixels = (await image.toByteData())!.buffer.asUint32List();
    image.dispose();
    return (png: png!.buffer.asUint8List(), colours: {...pixels}.length);
  }
}
