import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/catalog/helplines_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/intro/onboarding_screen.dart';
import 'package:trekperience/features/you/call_board.dart';
import 'package:trekperience/features/you/call_sign.dart';
import 'package:trekperience/features/you/credits_screen.dart';
import 'package:trekperience/features/you/credits_sources.dart';
import 'package:trekperience/features/you/helplines_screen.dart';
import 'package:trekperience/features/you/hold_bar.dart';
import 'package:trekperience/features/you/notice_look.dart';
import 'package:trekperience/features/you/notice_row.dart';
import 'package:trekperience/features/you/notifications_screen.dart';
import 'package:trekperience/features/you/settings_screen.dart';

import '../support/whole_app.dart';

/// Takes calls instead of the phone and writes down who was rung. It goes
/// through the channel that url_launcher falls back to in tests.
List<String> tapCalls() {
  final rung = <String>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') rung.add((call.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return rung;
}

/// What the clipboard was given last.
List<String> watchClipboard() {
  final copied = <String>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return copied;
}

Future<void> reach(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 220, scrollable: find.byType(Scrollable).first);
  await Scrollable.ensureVisible(tester.element(target), alignment: .4);
  await letSettle(tester, 1);
}

Trek trek(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

void main() {
  group('who to call', () {
    CallPlace placeOf(String id) =>
        CallPlace(trek(id).state, district: trek(id).district, trek: trek(id));

    test('112 is never among the rest, and every other number appears once', () {
      for (final place in [null, for (final trek in catalogTreks) placeOf(trek.id)]) {
        final board = CallBoard.of(place);
        final numbers = [
          for (final line in [...board.quick, ...board.local, ...board.india]) ...line.numbers,
        ];
        expect(numbers, isNot(contains('112')));
        expect(numbers.toSet(), hasLength(numbers.length), reason: place?.trek?.id);
        expect([for (final line in board.quick) line.name], ['Ambulance', 'Police', 'Fire']);
      }
    });

    test('Goechala leads to West Sikkim first', () {
      final board = CallBoard.of(placeOf('goechala'));
      expect(board.local.first.name, 'Gyalshing (West Sikkim) control room');
      expect(board.local.where((line) => line.district != null), hasLength(1));
      expect(board.elsewhere, 4);
      expect(CallBoard.of(const CallPlace('Sikkim')).elsewhere, 0);
    });

    test('an ambulance in the Andamans is 102', () {
      final andaman = CallBoard.of(const CallPlace('Andaman and Nicobar Islands'));
      expect(andaman.quick.first.number, '102');
      expect(CallBoard.of().quick.first.number, '108');
    });

    test('a place is found by state, trek, district or valley', () {
      List<CallPlace> find(String typed) => findCallPlaces(typed, catalogTreks);
      expect(find('kedarkanta').single.trek?.name, 'Kedarkantha');
      expect(find('har ki doon').single.trek?.name, 'Har Ki Dun');
      expect(find('kedarkantah').single.trek?.name, 'Kedarkantha');
      expect(find('uttrakhand'), isNotEmpty);
      expect(find(''), hasLength(callStates.length));
      expect(find('sikk').first.state, 'Sikkim');
      expect(find(' GOECHALA ').single.district, 'Gyalshing');
      expect(find('manali').single.district, 'Kullu');
      expect(find('nowhere'), isEmpty);
    });

    test('hours are only claimed where they are known', () {
      Helpline line(String name) => helplines.firstWhere((line) => line.name == name);
      expect(hoursOf(line('All emergencies')), 'Day and night');
      expect(hoursOf(line('Forest helpline')), 'Hours not confirmed');
      // Its own text says 8 am to 8 pm.
      expect(hoursOf(line('Meghalaya Tourism helpline')), isNull);
    });
  });

  group('helplines', () {
    testWidgets('112 rings for someone who never signed in', (tester) async {
      final rung = tapCalls();
      final app = await WholeApp.start(tester);
      await app.go(Routes.helplines);
      expect(app.at, Routes.helplines);
      await tester.tap(find.text('112'));
      await tester.pump();
      expect(rung, ['tel:112']);
    });

    testWidgets('a place nobody knows still leaves 112 and every state', (tester) async {
      await pumpScreen(tester, const HelplinesScreen(), as: null);
      final field = find.byType(TextField);
      await tester.scrollUntilVisible(field, 200, scrollable: find.byType(Scrollable).first);
      await tester.enterText(field, 'nowhere at all');
      await letSettle(tester);
      expect(find.textContaining('We do not know that place. Call 112'), findsOneWidget);
      expect(find.text(callStates.first), findsOneWidget);
    });

    testWidgets('112 follows the thumb once the sign has gone', (tester) async {
      final rung = tapCalls();
      await pumpScreen(tester, const HelplinesScreen(), as: null);
      final dock = find.descendant(of: find.byType(CallDock), matching: find.text('Call 112'));
      expect(dock, findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
      await letSettle(tester, 1);
      await tester.tap(dock);
      expect(rung, ['tel:112']);
    });

    testWidgets('someone without a trek picks where they are', (tester) async {
      await pumpScreen(tester, const HelplinesScreen(), as: null);
      await reach(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'goech');
      await tester.pump();
      await tester.tap(find.text('Goechala'));
      await letSettle(tester, 1);
      await reach(tester, find.text('Gyalshing (West Sikkim) control room'));
      expect(find.text('Gyalshing district'), findsOneWidget);
      expect(find.text('Gangtok control room'), findsNothing);
      await reach(tester, find.text('Other districts'));
      await tester.tap(find.text('Other districts'));
      await letSettle(tester, 1);
      await reach(tester, find.text('Gangtok control room'));
    });

    testWidgets('a trek in Sikkim brings its own numbers up', (tester) async {
      final rung = tapCalls();
      final copied = watchClipboard();
      final goechala = trek('goechala');
      final start = testNow.plusDays(3);
      final trip = Trip(
        trek: goechala,
        booking: Booking(
          id: 'bk-t',
          userId: 'u-ananya',
          trekId: goechala.id,
          batchId: 'ba-t',
          code: 'TRK-TEST2',
          people: const [],
          fare: const Fare(base: 0, extras: 0, discount: 0, gst: 0),
          paidWith: 'UPI',
          createdAt: testNow,
        ),
        batch: Batch(
          id: 'ba-t',
          trekId: goechala.id,
          organiserId: 'u-meera',
          start: start,
          days: 8,
          meetingPoint: 'Yuksom',
          capacity: 12,
          priceInr: 1000,
        ),
      );
      await pumpScreen(
        tester,
        const HelplinesScreen(),
        overrides: [nextTripProvider.overrideWithValue(trip)],
      );
      await reach(tester, find.text('Gyalshing (West Sikkim) control room'));
      expect(find.text('For Goechala, in 3 days.'), findsOneWidget);
      await tester.tap(find.text('03595-250633'));
      await tester.pump();
      expect(rung, ['tel:03595250633']);

      await tester.longPress(find.text('03595-250633'));
      await tester.pump();
      expect(copied, ['03595-250633']);
      expect(rung, hasLength(1));
    });
  });

  group('settings', () {
    testWidgets('choices apply at once and are kept', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      await app.go(Routes.settings);
      AppSettings now() => app.container.read(settingsProvider);
      BuildContext page() => tester.element(find.byType(SettingsScreen));

      await tester.tap(find.text('Night'));
      await letSettle(tester, 3);
      expect(Theme.of(page()).brightness, Brightness.dark);

      await tester.tap(find.text('Feet'));
      await letSettle(tester);
      expect(now().feet, isTrue);

      await reach(tester, find.text('Less movement'));
      await tester.tap(find.text('Less movement'));
      await letSettle(tester, 1);
      expect(MediaQuery.disableAnimationsOf(page()), isTrue);

      await reach(tester, find.text('Live forecast'));
      await tester.tap(find.text('Live forecast'));
      await letSettle(tester, 1);
      expect(find.textContaining('Nothing is sent'), findsOneWidget);

      final kept = AppSettings.fromJson(now().toJson());
      expect(
        (kept.themeMode, kept.feet, kept.reduceMotion, kept.liveWeather),
        ('dark', true, true, false),
      );
    });

    testWidgets('a switch is one thing for a screen reader, and says if it is on', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, const SettingsScreen());
      await reach(tester, find.text('Touch feedback'));
      final node = tester.getSemantics(find.text('Touch feedback')).getSemanticsData();
      expect(node.label, contains('Touch feedback'));
      expect(node.flagsCollection.isToggled.toBoolOrNull(), isTrue);
      semantics.dispose();
    });

    testWidgets('the demo starts afresh only when it is held long enough', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      app.container.read(settingsProvider.notifier).change((s) => s.copyWith(feet: true));
      app.container.read(postsProvider.notifier).toggleShabash('po-permits');
      final liked = app.container.read(postsProvider);
      await app.go(Routes.settings);
      await reach(tester, find.text('Start the demo afresh'));
      await tester.tap(find.text('Start the demo afresh'));
      await letSettle(tester, 1);

      final bar = tester.getCenter(find.byType(HoldBar));
      final short = await tester.startGesture(bar);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(HoldBar.hold * .7);
      await short.up();
      await letSettle(tester, 1);
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
      expect(app.container.read(postsProvider), same(liked));

      final long = await tester.startGesture(bar);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(HoldBar.hold * 1.1);
      await long.up();
      await letSettle(tester);
      expect(app.container.read(sessionProvider).isSignedIn, isFalse);
      expect(app.container.read(postsProvider), isNot(same(liked)));
      expect(app.container.read(settingsProvider).feet, isTrue);
      expect(app.at, Routes.welcome);
    });

    testWidgets('the welcome can be watched again', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      await app.go(Routes.settings);
      await reach(tester, find.text('Watch the welcome again'));
      await tester.tap(find.text('Watch the welcome again'));
      await letSettle(tester);
      expect(app.at, Routes.welcomeAgain);
      expect(find.byType(OnboardingScreen), findsOne);
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
      await tester.tap(find.bySemanticsLabel('Close'));
      await letSettle(tester);
      expect(app.at, Routes.settings);
      expect(app.container.read(sessionProvider).userId, 'u-ananya');
    });

    testWidgets('signing out leads to the door', (tester) async {
      final app = await WholeApp.start(tester, as: 'u-ananya');
      await app.go(Routes.settings);
      await reach(tester, find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await letSettle(tester);
      expect(app.at, Routes.signIn);
    });
  });

  group('notifications', () {
    int unread(ProviderContainer app) => app.read(unreadCountProvider);

    testWidgets('open what they are about and count down', (tester) async {
      final app = await pumpScreen(tester, const NotificationsScreen());
      final before = unread(app);
      final first = app.read(myNoticesProvider).first;
      expect(before, greaterThan(1));
      await tester.tap(find.text(first.title));
      await letSettle(tester, 1);
      expect(pushed.single, first.route);
      expect(unread(app), before - 1);
    });

    testWidgets('a swipe marks one as read and leaves it there', (tester) async {
      final app = await pumpScreen(tester, const NotificationsScreen());
      final before = unread(app);
      final first = app.read(myNoticesProvider).first;
      await tester.drag(find.text(first.title), const Offset(-220, 0));
      await letSettle(tester, 1);
      expect(unread(app), before - 1);
      expect(find.text(first.title), findsOneWidget);
      expect(pushed, isEmpty);
      // Read already: there is nothing left to swipe for.
      await tester.drag(find.text(first.title), const Offset(-220, 0));
      await letSettle(tester, 1);
      expect(unread(app), before - 1);
    });

    testWidgets('all of them at once', (tester) async {
      final app = await pumpScreen(tester, const NotificationsScreen());
      await tester.tap(find.text('Mark all as read'));
      await letSettle(tester);
      expect(unread(app), 0);
      expect(find.text('You have read everything.'), findsOneWidget);
      expect(find.text('Mark all as read'), findsNothing);
    });

    testWidgets('many can be narrowed to one kind', (tester) async {
      final app = await pumpScreen(tester, const NotificationsScreen(), as: 'u-kabir');
      await tester.tap(find.text('Safety').first);
      await letSettle(tester, 1);
      final rows = tester.widgetList<NoticeRow>(find.byType(NoticeRow));
      expect(rows, isNotEmpty);
      expect(rows.map((row) => row.notice.kind).toSet(), {NoticeKind.safety});
      expect(app.read(myNoticesProvider).map((n) => n.kind).toSet(), hasLength(greaterThan(1)));
    });

    testWidgets('an incident nobody has closed stands above the day', (tester) async {
      final app = await pumpScreen(tester, const NotificationsScreen(), as: 'u-kabir');
      final open = [
        for (final incident in app.read(visibleIncidentsProvider))
          if (incident.isOpen) Routes.incident(incident.id),
      ];
      expect(open, isNotEmpty);
      double topOf(Finder finder) => tester.getTopLeft(finder).dy;
      expect(topOf(find.text('Still open')), lessThan(topOf(find.text('Today'))));
      final urgent = find.ancestor(
        of: find.byIcon(Icons.sos_rounded),
        matching: find.byType(NoticeRow),
      );
      expect(open, contains(tester.widget<NoticeRow>(urgent).notice.route));
      expect(topOf(urgent), lessThan(topOf(find.text('Today'))));
    });

    testWidgets('each shows what it is about, and a reply who wrote it', (tester) async {
      await pumpScreen(tester, const NotificationsScreen());
      NoticeTile tileIn(String title) => tester.widget(
        find.descendant(
          of: find.ancestor(of: find.text(title), matching: find.byType(NoticeRow)),
          matching: find.byType(NoticeTile),
        ),
      );
      expect(tileIn('Bikram replied to you').look.personId, isNotNull);
      expect(tileIn('6 days to go').look.tone, NoticeTone.plain);
      await reach(tester, find.textContaining('Booking cancelled'));
      expect(tileIn('Booking cancelled: Rajmachi').look.tone, NoticeTone.setback);
    });

    test('a notice says itself whether something is off, and an old one by its words', () {
      Notice saved(String title, {bool? isSetback}) => Notice.fromJson(
        Notice(
          id: 'n',
          kind: NoticeKind.booking,
          title: title,
          body: '',
          at: testNow,
          isSetback: isSetback,
        ).toJson(),
      );
      NoticeTone toneOf(Notice notice) => NoticeLook.of(notice).tone;
      expect(toneOf(saved('The trip does not run', isSetback: true)), NoticeTone.setback);
      expect(toneOf(saved('The pass is closed again', isSetback: false)), NoticeTone.plain);
      expect(toneOf(saved('Booking cancelled: Rajmachi')), NoticeTone.setback);
      expect(toneOf(saved('6 days to go')), NoticeTone.plain);
    });

    testWidgets('say so when there are none', (tester) async {
      await pumpScreen(
        tester,
        const NotificationsScreen(),
        overrides: [myNoticesProvider.overrideWithValue(const [])],
      );
      expect(find.text('Nothing yet'), findsOneWidget);
    });
  });

  testWidgets('credits show the pages behind a trek', (tester) async {
    final opened = tapCalls();
    await pumpScreen(tester, const CreditsScreen());
    await reach(tester, find.text('See the pages'));
    await tester.tap(find.text('See the pages'));
    await letSettle(tester, 1);
    final first = catalogTreks.first;
    await tester.tap(find.text(first.name));
    await letSettle(tester, 1);
    await tester.tap(find.text(plainAddress(first.sources.first)));
    await tester.pump();
    expect(opened, [first.sources.first]);
  });

  testWidgets('credits bring the licences of what is not a package', (tester) async {
    await pumpScreen(tester, const CreditsScreen());
    await reach(tester, find.text('Read all licences'));
    await tester.tap(find.text('Read all licences'));
    await letSettle(tester);
    expect(find.text('Anek (font)'), findsOneWidget);
    await tester.runAsync(() async {
      final all = await LicenseRegistry.licenses.toList();
      final font = all.firstWhere((entry) => entry.packages.contains('Anek (font)'));
      expect(font.paragraphs.map((p) => p.text).join(), contains('SIL OPEN FONT LICENSE'));
    });
  });

  for (final screen in const [
    HelplinesScreen(),
    SettingsScreen(),
    NotificationsScreen(),
    CreditsScreen(),
  ]) {
    testWidgets('$screen fits everybody, day and dark, large and small', (tester) async {
      for (final who in [if (screen is HelplinesScreen) null, 'u-ishaan', 'u-stanzin', 'u-meera']) {
        for (final (dark, size, text, still) in [
          (false, const Size(390, 844), 1.0, false),
          (true, const Size(320, 640), 1.6, true),
        ]) {
          await pumpScreen(
            tester,
            screen,
            as: who,
            dark: dark,
            size: size,
            textScale: text,
            still: still,
          );
          final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
          for (var i = 0; i < 20 && page.pixels < page.maxScrollExtent; i++) {
            page.jumpTo((page.pixels + 400).clamp(0, page.maxScrollExtent));
            await tester.pump(const Duration(milliseconds: 500));
          }
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
