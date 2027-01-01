import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/util/format.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/pass_picture.dart';
import 'package:trekperience/features/booking/pass_screen.dart';
import 'package:trekperience/features/organiser/assign_leaders_screen.dart';
import 'package:trekperience/features/organiser/batch_detail.dart';
import 'package:trekperience/features/organiser/batch_editor_screen.dart';
import 'package:trekperience/features/organiser/batch_form_parts.dart';
import 'package:trekperience/features/organiser/batch_seed.dart';
import 'package:trekperience/features/organiser/batch_sheet.dart';
import 'package:trekperience/features/organiser/batches_screen.dart';
import 'package:trekperience/features/organiser/catalogue_screen.dart';
import 'package:trekperience/features/organiser/departures.dart';
import 'package:trekperience/features/organiser/needs.dart';
import 'package:trekperience/features/organiser/organiser_home_screen.dart';
import 'package:trekperience/features/organiser/season_board.dart';
import 'package:trekperience/features/organiser/trek_studio_screen.dart';
import 'package:trekperience/features/you/you_screen.dart';

import '../support/app.dart';

const _meera = 'u-meera', _member = 'u-ananya', _admin = 'u-kabir', _stanzin = 'u-stanzin';

extension on ProviderContainer {
  void handTo(String userId) => read(sessionProvider.notifier).signInAs(userId);

  Batch batch(String id) => read(batchesProvider).firstWhere((batch) => batch.id == id);

  /// A batch of Meera's with seats left, weeks away, on [trekId].
  Batch open({String trekId = 'brahmatal', int capacity = 12}) =>
      read(batchesProvider.notifier).create(
        trekId: trekId,
        start: DateTime(2027, 2, 22),
        days: read(trekByIdProvider(trekId))!.days,
        capacity: capacity,
        priceInr: 9000,
        meetingPoint: 'The bus stand',
      );

  void findLeader(Batch batch) => read(batchesProvider.notifier).assignLeader(
    batch.id,
    read(leaderOptionsProvider(batch.id)).firstWhere((o) => o.busyWith == null).leader.id,
  );

  Booking book(Batch batch) {
    handTo(_member);
    final booking = read(bookingsProvider.notifier).book(
      batchId: batch.id,
      people: const [Participant(name: 'Ananya Rao', age: 29)],
    );
    handTo(_meera);
    return booking;
  }
}

Finder _button(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is SunButton && widget.label == label) ||
      (widget is QuietButton && widget.label == label),
);

Finder _entry(String label) => find.byWidgetPredicate((w) => w is Entry && w.label == label);

Finder _stepper(String label) =>
    find.byWidgetPredicate((w) => w is CountStepper && w.label == label);

Future<void> _tap(WidgetTester tester, Finder what, [int seconds = 2]) async {
  await tester.ensureVisible(what);
  await tester.pump();
  await tester.tap(what);
  await letSettle(tester, seconds);
}

Future<void> _type(WidgetTester tester, Finder field, String words) async {
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, words);
  await tester.pump();
}

Future<void> _slide(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(SlideToConfirm));
  await tester.pump();
  await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
  await letSettle(tester, 3);
}

/// What the phone was asked to send out of the app.
List<String> _listen(WidgetTester tester) {
  final sent = <String>[];
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    sent.add('${(call.arguments as Map)['text']}');
    return 'done';
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  return sent;
}

final _onStage = ValueNotifier<Widget>(const Scaffold());

class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder(valueListenable: _onStage, builder: (context, screen, _) => screen);
}

Future<void> _show(WidgetTester tester, Widget screen) async {
  _onStage.value = screen;
  await letSettle(tester);
}

void main() {
  setUpAll(loadFonts);
  setUp(() => _onStage.value = const Scaffold());

  group('a new batch', () {
    testWidgets('keeps what was typed while another trek is looked at', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      app.read(batchSeedProvider.notifier).plant(trekId: 'brahmatal', around: testNow);
      await _show(tester, const BatchEditorScreen());
      await _type(tester, _entry('Note'), 'Bring your own bottle.');
      await _tap(tester, find.text('Change'));
      expect(find.byType(TrekChoice), findsOneWidget);

      // Back leads to the draft and not out of the page.
      await tester.binding.handlePopRoute();
      await letSettle(tester);
      expect(find.byType(TrekChoice), findsNothing);
      expect(find.text('Bring your own bottle.'), findsWidgets);

      // And on another trek the words come along.
      await _tap(tester, find.text('Change'));
      final choice = tester.widget<TrekChoice>(find.byType(TrekChoice));
      choice.onPick(app.read(trekByIdProvider('kedarkantha'))!);
      await letSettle(tester);
      expect(find.text('Bring your own bottle.'), findsWidgets);
      expect(find.textContaining('Kedarkantha'), findsWidgets);
    });

    testWidgets('on a closed trek says so once, and offers another', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final closed = app.read(treksProvider).firstWhere((trek) => trek.isClosed);
      app.read(batchSeedProvider.notifier).plant(trekId: closed.id, around: testNow);
      await _show(tester, const BatchEditorScreen());
      expect(find.textContaining('no date can open on it'), findsOneWidget);
      expect(_button('Open this batch'), findsNothing);
      await _tap(tester, _button('Pick another trek'));
      expect(find.byType(TrekChoice), findsOneWidget);
    });

    testWidgets('cannot be sold for nothing', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      app.read(batchSeedProvider.notifier).plant(trekId: 'brahmatal', around: testNow);
      await _show(tester, const BatchEditorScreen());
      final before = app.read(batchesProvider).length;
      await _type(tester, _entry('One seat, before GST'), '0');
      await _tap(tester, _button('Open this batch'));
      expect(app.read(batchesProvider), hasLength(before));
      expect(find.text('Say what one seat costs.'), findsWidgets);
    });

    testWidgets('is not called bookable while booking is closed', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _admin);
      app.read(flagsProvider.notifier).set(const AppFlags(bookingOpen: false));
      app.handTo(_meera);
      app.read(batchSeedProvider.notifier).plant(trekId: 'brahmatal', around: testNow);
      await _show(tester, const BatchEditorScreen());
      await _tap(tester, _button('Open this batch'), 1);
      expect(find.textContaining('can be booked now'), findsNothing);
      expect(find.textContaining('once an admin opens booking again'), findsOneWidget);
    });
  });

  group('new days for a batch', () {
    testWidgets('are asked about, with everybody they concern', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final batch = app.open();
      final booking = app.book(batch);
      await _show(tester, BatchEditorScreen(batchId: batch.id));
      tester.widget<CountStepper>(_stepper('Days')).onChanged(batch.days + 1);
      await letSettle(tester);

      await _tap(tester, _button('Save changes'));
      expect(find.text(booking.leadName), findsWidgets);
      expect(find.text('Will be'), findsOneWidget);
      await _tap(tester, _button('Keep the old days'));
      expect(app.batch(batch.id).days, batch.days);

      await _tap(tester, _button('Save changes'));
      await _type(tester, _entry('Reason'), 'the pass is under snow');
      await _slide(tester);
      expect(app.batch(batch.id).days, batch.days + 1);

      // The traveller finds both on their trip, and may leave with everything.
      app.handTo(_member);
      _onStage.value = PassScreen(bookingId: booking.id);
      GoRouter.of(tester.element(find.text(Routes.batches))).go('/');
      await letSettle(tester);
      await tester.scrollUntilVisible(
        find.textContaining('This trip now ends on'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('The pass is under snow.'), findsWidgets);
      expect(find.textContaining('all ${Format.inr(booking.fare.total)} comes back'), findsWidgets);
      final cancel = find.text('Cancel this trip');
      await tester.scrollUntilVisible(cancel, 200, scrollable: find.byType(Scrollable).first);
      await _tap(tester, cancel);
      expect(find.textContaining('That is all you paid'), findsOneWidget);
      await _slide(tester);
      expect(app.read(bookingByIdProvider(booking.id))!.refundInr, booking.fare.total);
    });

    testWidgets('need no question when nobody has a seat', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final batch = app.open();
      await _show(tester, BatchEditorScreen(batchId: batch.id));
      tester.widget<CountStepper>(_stepper('Days')).onChanged(batch.days + 1);
      await letSettle(tester);
      await _tap(tester, _button('Save changes'));
      expect(find.byType(SlideToConfirm), findsNothing);
      expect(app.batch(batch.id).days, batch.days + 1);
    });
  });

  group('the sheet of a batch', () {
    testWidgets('shares a date as the sample it is, with its access', (tester) async {
      final sent = _listen(tester);
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final batch = app.open();
      app.findLeader(batch);
      unawaited(showBatch(tester.element(find.byType(_Stage)), batch.id));
      await letSettle(tester);
      await _tap(tester, _button('Share the date'));
      expect(sent.single, contains('not a real departure'));
      expect(sent.single, contains('checked on 1 Jan 2027'));
    });

    testWidgets('a pass sent on says the same, in the picture too', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final booking = app.book(app.open());
      app.handTo(_member);
      final trip = app.read(myTripsProvider).firstWhere((t) => t.booking.id == booking.id);
      await _show(
        tester,
        FittedBox(
          child: SizedBox(width: PassPicture.width, child: PassPicture(trip)),
        ),
      );
      expect(find.textContaining('not a real departure'), findsOneWidget);
    });

    testWidgets('does not offer to sell what nobody can book', (tester) async {
      final app = await pumpScreen(tester, const _Stage(), as: _meera);
      final batch = app.open();
      app.findLeader(batch);
      app.handTo(_admin);
      app.read(treksProvider.notifier).setPaused(batch.trekId, true);
      app.handTo(_meera);
      unawaited(showBatch(tester.element(find.byType(_Stage)), batch.id));
      await letSettle(tester);
      expect(_button('Share the date'), findsNothing);
      expect(_button('Share'), findsNothing);
      expect(find.text('Brahmatal is paused'), findsOneWidget);
      // One way to the room, under the name everybody else knows it by.
      expect(_button('Batch room'), findsNothing);
      await _tap(tester, _button('Open the batch room'));
      expect(pushed.last, Routes.room(batch.id));
    });
  });

  testWidgets('the list under the board holds still while the board comes in', (tester) async {
    await pumpScreen(tester, const _Stage(), as: _meera);
    _onStage.value = const BatchesScreen();
    await tester.pump();
    final heading = find.descendant(
      of: find.byType(BatchesScreen),
      matching: find.text('This week'),
    );
    final tops = <double>{};
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(heading, findsWidgets, reason: 'frame $i');
      tops.add(tester.getRect(find.byType(SeasonBoard)).bottom.roundToDouble());
    }
    expect(tops, hasLength(1));
  });

  testWidgets('a draft that waits can be seen, and the plus asks first', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _meera);
    app
        .read(studioDraftProvider.notifier)
        .change((d) => d.copyWith(name: 'Deoria Tal Loop', state: 'Uttarakhand'));
    await _show(tester, const CatalogueScreen());
    expect(find.text('Deoria Tal Loop'), findsWidgets);
    expect(find.text('Not sent yet. Go on'), findsOneWidget);

    final plus = find.byWidgetPredicate((w) => w is RoundAction && w.label == 'List a new trek');
    await tester.tap(plus);
    await letSettle(tester);
    expect(pushed, isEmpty);
    expect(app.read(studioDraftProvider).isBlank, isFalse);
    await _tap(tester, find.text('Start a new one'));
    expect(app.read(studioDraftProvider).isBlank, isTrue);
    expect(pushed.last, Routes.studio);
  });

  testWidgets('a waiting draft has its name on You and on a first day too', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _admin);
    app.read(usersProvider.notifier).setRole('u-ishaan', Role.organiser);
    app.handTo('u-ishaan');
    await _show(tester, const OrganiserHomeScreen());
    expect(_button('List a trek of your own'), findsOneWidget);
    app.read(studioDraftProvider.notifier).change((d) => d.copyWith(name: 'Deoria Tal Loop'));
    await letSettle(tester);
    expect(_button('Go on with Deoria Tal Loop'), findsOneWidget);

    await _show(tester, const YouScreen());
    final row = find.byWidgetPredicate(
      (w) => w is TrailRow && w.title == 'Go on with Deoria Tal Loop',
    );
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).first);
    await _tap(tester, row);
    expect(pushed.last, Routes.studio);
    expect(app.read(studioDraftProvider).name, 'Deoria Tal Loop');
  });

  testWidgets('a listing that was only looked at is not in the way of a new one', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _meera);
    final listing = app.read(trekByIdProvider('phulara-ridge'))!;
    app.read(studioDraftProvider.notifier).reopen(listing);
    expect(app.read(waitingDraftProvider), isNull);
    await _show(tester, const CatalogueScreen());
    expect(find.textContaining('Go on'), findsNothing);
    final plus = find.byWidgetPredicate((w) => w is RoundAction && w.label == 'List a new trek');
    await _tap(tester, plus);
    expect(pushed.last, Routes.studio);
    expect(app.read(studioDraftProvider).isBlank, isTrue);
  });

  testWidgets('a listing with changes that were not sent waits, and says for what', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _meera);
    final listing = app.read(trekByIdProvider('phulara-ridge'))!;
    app.read(studioDraftProvider.notifier)
      ..reopen(listing)
      ..change((d) => d.copyWith(water: 'None after the second camp'));
    await _show(tester, const CatalogueScreen());
    await tester.scrollUntilVisible(
      find.text('Your changes are not sent yet. Go on'),
      200,
      scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).first,
    );
    app.handTo(_admin);
    app.read(approvalsProvider.notifier).decide('ap-phulara-ridge', true);
    app.handTo(_meera);
    await letSettle(tester);
    expect(find.textContaining('cannot be sent any more'), findsOneWidget);
  });

  testWidgets('a trek that was paused offers no new date', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _admin);
    app.read(treksProvider.notifier).setPaused('brahmatal', true);
    app.handTo(_meera);
    app.read(batchSeedProvider.notifier).plant(trekId: 'brahmatal', around: testNow);
    await _show(tester, const BatchEditorScreen());
    expect(find.byType(TrekChoice), findsOneWidget);
    // What was meant for this page does not turn up on the next one.
    expect(app.read(batchSeedProvider).around, isNull);
  });

  testWidgets('a line about a batch on home leads to where it can be dealt with', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _meera);
    final ahead = app.read(departuresProvider).firstWhere((d) => d.isAhead).trek;
    app.read(treksProvider.notifier).put(ahead.copyWith(access: Access.closed));
    final need = app.read(needsProvider).firstWhere((need) => need.batchId != null);
    await _show(tester, const OrganiserHomeScreen());
    final row = find.byWidgetPredicate((w) => w is TrailRow && w.title == need.title).first;
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await _tap(tester, row);
    expect(find.byType(BatchDetail), findsOneWidget);
  });

  testWidgets('a batch that was walked is only left to be closed', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _meera);
    final batch = app
        .read(batchesProvider)
        .firstWhere(
          (b) => app.read(batchBookingsProvider(b.id)).any((it) => it.checkedInIds.isNotEmpty),
        );
    // Nobody pressed the button on the morning it left.
    final asIfOpen = batch.copyWith(
      status: BatchStatus.open,
      start: testNow.subtract(Duration(days: batch.days + 1)),
      leaderId: batch.leaderId,
    );
    app.read(batchesProvider.notifier).state = [
      for (final other in app.read(batchesProvider)) other.id == batch.id ? asIfOpen : other,
    ];
    final need = app.read(needsProvider).firstWhere((need) => need.batchId == batch.id);
    expect(need.title, endsWith('back?'));
    await _show(tester, BatchEditorScreen(batchId: batch.id));
    expect(find.text('Mark as completed'), findsOneWidget);
    expect(find.text('Call off'), findsNothing);
  });

  testWidgets('the studio asks where the facts come from and when they were checked', (
    tester,
  ) async {
    final app = await pumpScreen(tester, const TrekStudioScreen(), as: _meera);
    app.read(studioDraftProvider.notifier).go(StudioStep.safety);
    await letSettle(tester);
    expect(find.textContaining('Say where these facts come from.'), findsOneWidget);
    final field = find.byWidgetPredicate((w) => w is Entry && w.help == 'One to a line.');
    await _type(tester, field, 'The range office in Sankri\nforest.example.in/rules');
    await _tap(tester, _button('Pick the day you checked them'));
    await _tap(tester, find.text('OK'));
    expect(_button('I checked this on 9 Jan 2027'), findsOneWidget);
    final trek = app.read(studioDraftProvider).toTrek();
    expect(trek.sources, ['The range office in Sankri', 'forest.example.in/rules']);
    expect(trek.checkedOn, '2027-01-09');
  });

  testWidgets('You and Leaders count the same batches without a leader', (tester) async {
    final app = await pumpScreen(tester, const _Stage(), as: _admin);
    app.read(usersProvider.notifier).setSuspended(_stanzin, true, reason: 'Away from work');
    app.handTo(_meera);
    await _show(tester, const AssignLeadersScreen());
    final line = tester.widget<Text>(find.textContaining('to lead')).data!;
    final count = RegExp(r'\d+').firstMatch(line)![0];
    await _show(tester, const YouScreen());
    final row = find.byWidgetPredicate((w) => w is TrailRow && w.title == 'Assign leaders');
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<TrailRow>(row).detail, startsWith('$count '));
    await _show(tester, const BatchesScreen());
    final below = find.textContaining('no leader');
    await tester.scrollUntilVisible(below, 300, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<Text>(below.last).data, startsWith('$count '));
  });
}
