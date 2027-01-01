import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/field_screen.dart';
import 'package:trekperience/features/leader/head_ring.dart';
import 'package:trekperience/features/leader/headcount_screen.dart';
import 'package:trekperience/features/leader/health_round_screen.dart';
import 'package:trekperience/features/leader/leader_today_screen.dart';
import 'package:trekperience/features/leader/pass_camera.dart';
import 'package:trekperience/features/leader/reading_stone.dart';
import 'package:trekperience/features/leader/roster_screen.dart';
import 'package:trekperience/features/leader/scan_screen.dart';

import '../support/app.dart';

const _stanzin = 'u-stanzin';

/// The batch that is on the trail on the day the tests happen.
const _out = 'ba-brahmatal-20270108';

Future<void> _scroll(WidgetTester tester, double by) async {
  await tester.drag(find.byType(CustomScrollView).first, Offset(0, -by));
  await letSettle(tester, 2);
}

void main() {
  setUpAll(loadFonts);

  Future<void> roster(WidgetTester tester, {bool dark = false}) =>
      pumpScreen(tester, const RosterScreen(), as: _stanzin, dark: dark, tab: Routes.roster);

  testWidgets('roster', (tester) async {
    await roster(tester);
    await letSettle(tester);
    await shoot(tester, 'leader_roster');
    await tester.tap(find.bySemanticsLabel(RegExp('^Bhavana Reddy is not here')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 620));
    await shoot(tester, 'leader_roster_brush');
    await letSettle(tester);
    await shoot(tester, 'leader_roster_ticked');
    await tester.tap(find.text('Harpreet Gill'));
    await letSettle(tester);
    await shoot(tester, 'leader_roster_person');
  });

  testWidgets('roster dark', (tester) async {
    await roster(tester, dark: true);
    await letSettle(tester);
    await shoot(tester, 'leader_roster_dark');
    await tester.tap(find.bySemanticsLabel(RegExp('Change batch')));
    await letSettle(tester);
    await shoot(tester, 'leader_roster_batches');
    await tester.tap(find.text('Dayara Bugyal').last);
    await letSettle(tester);
    await shoot(tester, 'leader_roster_over');
  });

  Future<(ProviderContainer, PretendCamera)> scan(
    WidgetTester tester, {
    CameraTrouble? trouble,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    final camera = PretendCamera(trouble);
    final read = await pumpScreen(
      tester,
      const ScanScreen(),
      as: _stanzin,
      size: size,
      textScale: textScale,
      overrides: [passCameraProvider.overrideWithValue(() => camera)],
    );
    await letSettle(tester);
    return (read, camera);
  }

  String passOf(ProviderContainer read, String bookingId) {
    final booking = read.read(bookingByIdProvider(bookingId))!;
    return BoardingPass.of(booking, read.read(batchByIdProvider(booking.batchId))!).encode();
  }

  testWidgets('scan', (tester) async {
    final (read, camera) = await scan(tester);
    await shoot(tester, 'leader_scan');
    final pass = passOf(
      read,
      read.read(bookingsProvider).firstWhere((b) => b.code == 'TRK-A56DA').id,
    );
    camera.show(pass);
    await tester.pump();
    for (final ms in [240, 200, 260, 1100]) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'leader_scan_$ms');
    }
    await letSettle(tester);
    await shoot(tester, 'leader_scan_after');
    camera.show('${pass}x');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await shoot(tester, 'leader_scan_damaged');
  });

  testWidgets('scan without camera', (tester) async {
    await scan(tester, trouble: CameraTrouble.refused);
    await shoot(tester, 'leader_scan_refused');
    await tester.tap(find.text('Type the code'));
    await letSettle(tester);
    await shoot(tester, 'leader_scan_pad');
    await tester.tap(find.bySemanticsLabel('A'));
    await tester.tap(find.bySemanticsLabel('5'));
    await letSettle(tester);
    await shoot(tester, 'leader_scan_guess');
  });

  testWidgets('scan small', (tester) async {
    final (read, camera) = await scan(tester, size: const Size(320, 640), textScale: 1.6);
    await shoot(tester, 'leader_scan_small');
    camera.show(
      passOf(read, read.read(bookingsProvider).firstWhere((b) => b.code == 'TRK-A56DA').id),
    );
    await letSettle(tester);
    await shoot(tester, 'leader_scan_small_in');
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -300));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_scan_small_names');
    await tester.ensureVisible(find.text('Type a code instead'));
    await tester.tap(find.text('Type a code instead'));
    await letSettle(tester);
    await shoot(tester, 'leader_scan_small_pad');
  });

  testWidgets('roster small', (tester) async {
    await pumpScreen(
      tester,
      const RosterScreen(),
      as: _stanzin,
      tab: Routes.roster,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'leader_roster_small');
    await _scroll(tester, 300);
    await shoot(tester, 'leader_roster_small_2');
  });

  testWidgets('today small', (tester) async {
    await pumpScreen(
      tester,
      const LeaderTodayScreen(),
      as: _stanzin,
      tab: Routes.home,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'leader_today_small');
    await _scroll(tester, 420);
    await shoot(tester, 'leader_today_small_2');
  });

  Future<void> today(
    WidgetTester tester, {
    String as = _stanzin,
    DateTime? now,
    bool dark = false,
  }) =>
      pumpScreen(tester, const LeaderTodayScreen(), as: as, now: now, dark: dark, tab: Routes.home);

  testWidgets('today', (tester) async {
    await today(tester);
    await letSettle(tester, 4);
    await shoot(tester, 'leader_today');
    await _scroll(tester, 520);
    await shoot(tester, 'leader_today_scrolled');
  });

  testWidgets('today dark', (tester) async {
    await today(tester, dark: true, now: DateTime(2027, 1, 9, 18, 20));
    await letSettle(tester, 4);
    await shoot(tester, 'leader_today_dark');
    await _scroll(tester, 520);
    await shoot(tester, 'leader_today_dark_scrolled');
  });

  testWidgets('today ahead', (tester) async {
    await today(tester, as: 'u-sayali');
    await letSettle(tester, 4);
    await shoot(tester, 'leader_today_ahead');
    await _scroll(tester, 520);
    await shoot(tester, 'leader_today_ahead_scrolled');
  });

  testWidgets('today quiet', (tester) async {
    await today(tester, as: 'u-bikram');
    await letSettle(tester, 4);
    await shoot(tester, 'leader_today_quiet');
  });

  /// Sets one person's numbers by finger and answers no to all four.
  Future<void> measure(WidgetTester tester, {double oxygen = 30, double pulse = 20}) async {
    final stones = find.byType(ReadingStone).hitTestable();
    await tester.drag(stones.first, Offset(0, oxygen));
    await tester.drag(stones.last, Offset(0, pulse));
    await letSettle(tester, 1);
  }

  Future<ProviderContainer> health(
    WidgetTester tester, {
    DateTime? now,
    bool dark = false,
    bool still = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) => pumpScreen(
    tester,
    const HealthRoundScreen(batchId: _out),
    as: _stanzin,
    now: now ?? DateTime(2027, 1, 9, 18, 10),
    dark: dark,
    still: still,
    size: size,
    textScale: textScale,
  );

  testWidgets('health', (tester) async {
    await health(tester);
    await shoot(tester, 'leader_health');
    await measure(tester);
    await shoot(tester, 'leader_health_set');
    await tester.tap(find.text('Ask the four questions'));
    await letSettle(tester, 1);
    await tester.tap(find.bySemanticsLabel('Headache, severe'));
    for (final ask in ['Stomach, mild', 'Tired, mild', 'Dizzy, none']) {
      await tester.tap(find.bySemanticsLabel(ask));
    }
    await letSettle(tester);
    await shoot(tester, 'leader_health_asked');
    await tester.tap(find.text('Save Harpreet'));
    await letSettle(tester);
    await shoot(tester, 'leader_health_flag');
  });

  testWidgets('health summary', (tester) async {
    await health(tester, now: testNow);
    await letSettle(tester);
    await shoot(tester, 'leader_health_summary');
  });

  testWidgets('health dark', (tester) async {
    await health(tester, dark: true);
    await shoot(tester, 'leader_health_dark');
    await tester.drag(find.byType(ReadingStone).hitTestable().first, const Offset(0, 130));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await shoot(tester, 'leader_health_dark_brush');
    await letSettle(tester);
    await shoot(tester, 'leader_health_dark_low');
    await tester.drag(find.byType(PageView), const Offset(-300, 0), warnIfMissed: false);
    await letSettle(tester);
    await shoot(tester, 'leader_health_dark_next');
  });

  testWidgets('health small', (tester) async {
    await health(tester, size: const Size(320, 640), textScale: 1.6, still: true);
    await shoot(tester, 'leader_health_small');
    await tester.tap(find.text('Set oxygen and pulse'));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_health_small_stones');
    await measure(tester);
    await tester.tap(find.text('Ask the four questions'));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_health_small_ask');
    await tester.ensureVisible(find.text('No to all four'));
    await tester.tap(find.text('No to all four'));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_health_small_save');
  });

  testWidgets('health summary small', (tester) async {
    await health(
      tester,
      now: testNow,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
      dark: true,
    );
    await shoot(tester, 'leader_health_small_summary');
    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_health_small_summary_2');
  });

  Future<ProviderContainer> count(
    WidgetTester tester, {
    bool dark = false,
    bool still = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) => pumpScreen(
    tester,
    const HeadcountScreen(batchId: _out),
    as: _stanzin,
    dark: dark,
    still: still,
    size: size,
    textScale: textScale,
  );

  Future<void> see(WidgetTester tester, Iterable<String> names) async {
    for (final name in names) {
      final stone = find.bySemanticsLabel(RegExp('^$name .*not seen yet'));
      await tester.ensureVisible(stone);
      await tester.tap(stone);
      await tester.pump(const Duration(milliseconds: 90));
    }
  }

  const group = ['Aditya', 'Debjani', 'Harpreet', 'Karthik', 'Lakshmi', 'Sourav', 'Vikram'];

  testWidgets('count', (tester) async {
    await count(tester);
    await shoot(tester, 'leader_count');
    await see(tester, group.take(4));
    await tester.pump(const Duration(milliseconds: 60));
    await shoot(tester, 'leader_count_mid');
    await see(tester, group.skip(4).take(2));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_one_left');
    await tester.tap(find.text('Finish with 1 missing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await shoot(tester, 'leader_count_gather');
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_missing');
    await tester.ensureVisible(find.text('Found'));
    await tester.tap(find.text('Found'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    await shoot(tester, 'leader_count_close');
    await letSettle(tester);
    await shoot(tester, 'leader_count_done');
  });

  testWidgets('count one comes back', (tester) async {
    await count(tester, dark: true);
    await see(tester, group.take(5));
    await tester.tap(find.text('Finish with 2 missing'));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_two_dark');
    await tester.ensureVisible(find.text('Found').first);
    await tester.tap(find.text('Found').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await shoot(tester, 'leader_count_back');
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_back_after');
  });

  testWidgets('gates', (tester) async {
    for (final (name, screen, who, dark) in const [
      ('other', HeadcountScreen(batchId: _out), 'u-sayali', false),
      ('gone', HealthRoundScreen(batchId: 'gone'), _stanzin, true),
      ('scan_none', ScanScreen(), 'u-bikram', false),
      ('roster_none', RosterScreen(), 'u-bikram', false),
      ('today_none', LeaderTodayScreen(), 'u-bikram', true),
      ('field_none', FieldScreen(), 'u-bikram', false),
    ]) {
      await pumpScreen(tester, screen, as: who, dark: dark);
      await shoot(tester, 'leader_gate_$name');
    }
  });

  testWidgets('count taps', (tester) async {
    await count(tester, dark: true);
    await shoot(tester, 'leader_count_dark');
    await tester.tap(find.text('Just count'));
    await letSettle(tester, 1);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.bySemanticsLabel(RegExp('^Count one more')));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_taps');
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.bySemanticsLabel(RegExp('^Count one more')));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_over');
  });

  testWidgets('count small', (tester) async {
    await count(tester, size: const Size(320, 640), textScale: 1.6, still: true);
    await shoot(tester, 'leader_count_small');
    await see(tester, group.take(5));
    await shoot(tester, 'leader_count_small_mid');
    await tester.tap(find.text('Finish with 2 missing'));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_small_missing');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_count_small_rows');
  });

  testWidgets('field', (tester) async {
    await pumpScreen(tester, const FieldScreen(), as: _stanzin, tab: Routes.field);
    await shoot(tester, 'leader_field');
    await _scroll(tester, 560);
    await shoot(tester, 'leader_field_scrolled');
    await tester.tap(find.text('Lightning'));
    await letSettle(tester, 1);
    await shoot(tester, 'leader_field_card');
  });

  testWidgets('field dark', (tester) async {
    await pumpScreen(
      tester,
      const FieldScreen(),
      as: _stanzin,
      tab: Routes.field,
      dark: true,
      now: DateTime(2027, 1, 9, 16, 30),
    );
    await shoot(tester, 'leader_field_dark');
  });

  testWidgets('field quiet', (tester) async {
    await pumpScreen(tester, const FieldScreen(), as: 'u-sayali', tab: Routes.field);
    await shoot(tester, 'leader_field_quiet');
  });

  testWidgets('field small', (tester) async {
    await pumpScreen(
      tester,
      const FieldScreen(),
      as: _stanzin,
      tab: Routes.field,
      size: const Size(320, 640),
      textScale: 1.6,
      still: true,
    );
    await shoot(tester, 'leader_field_small');
    await _scroll(tester, 900);
    await shoot(tester, 'leader_field_small_2');
  });

  /// The largest groups there are, on a phone of usual size and a small one.
  testWidgets('ring of many', (tester) async {
    for (final (n, away, width, scale) in [
      (14, 5, 390.0, 1.0),
      (20, 3, 390.0, 1.0),
      (20, 2, 320.0, 1.6),
    ]) {
      final people = [
        for (var i = 0; i < n; i++)
          Participant(id: '$i', name: '${_names[i % _names.length]} Rao', age: 30),
      ];
      await pumpScreen(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 0),
            child: SingleChildScrollView(
              child: HeadRing(
                people: people,
                seen: {for (final person in people.skip(away)) person.id},
                height: 520,
                gathered: true,
                onTap: (_) {},
                middle: (_) => const SizedBox(),
              ),
            ),
          ),
        ),
        size: Size(width, 844),
        textScale: scale,
      );
      await shoot(tester, 'leader_ring_${n}_${width.round()}');
    }
  });
}

const _names = ['Ananya', 'Christopher', 'Vikram', 'Om', 'Lakshmi', 'Debjani', 'Harpreet'];

/// A camera that sees what the test holds up.
class PretendCamera implements PassCamera {
  PretendCamera([CameraTrouble? trouble])
    : state = ValueNotifier(CameraState(trouble: trouble, torch: trouble == null ? false : null));

  @override
  final ValueNotifier<CameraState> state;
  ValueChanged<String>? _onCode;

  void show(String code) => _onCode!(code);

  @override
  Widget view({required Rect window, required ValueChanged<String> onCode}) {
    _onCode = onCode;
    return CustomPaint(painter: _PhoneHeldUp(window));
  }

  @override
  Future<void> start() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> switchTorch() async =>
      state.value = CameraState(torch: !(state.value.torch ?? false));
  @override
  void dispose() => state.dispose();
}

class _PhoneHeldUp extends CustomPainter {
  _PhoneHeldUp(this.window);

  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8CA3AE), Color(0xFF6B5A48)],
        ).createShader(Offset.zero & size),
    );
    final phone = Rect.fromCenter(
      center: window.center.translate(4, 30),
      width: window.width * .82,
      height: window.height * 1.3,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(phone.inflate(7), const Radius.circular(26)),
        Paint()..color = const Color(0xFF12181C),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(phone, const Radius.circular(20)),
        Paint()..color = Colors.white,
      );
    final dark = Paint()..color = const Color(0xFF14202A);
    final cell = phone.width / 31, left = phone.left + cell * 3, top = phone.top + cell * 9;
    for (var i = 0; i < 25; i++) {
      for (var j = 0; j < 25; j++) {
        bool eye(int a, int b) => a < 7 && b < 7;
        final inEye = eye(i, j) || eye(24 - i, j) || eye(i, 24 - j);
        final on = inEye
            ? ((i % 18 % 6 == 0 || j % 18 % 6 == 0) ||
                  ((i % 18 - 3).abs() < 2 && (j % 18 - 3).abs() < 2))
            : (i * 7 + j * 13 + i * j) % 5 < 2;
        if (on) canvas.drawRect(Rect.fromLTWH(left + i * cell, top + j * cell, cell, cell), dark);
      }
    }
  }

  @override
  bool shouldRepaint(_PhoneHeldUp old) => old.window != window;
}
