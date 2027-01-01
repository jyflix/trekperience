import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/leader_today_screen.dart';
import 'package:trekperience/features/leader/pass_camera.dart';
import 'package:trekperience/features/leader/roster_screen.dart';
import 'package:trekperience/features/leader/scan_screen.dart';

import '../support/app.dart';

const _stanzin = 'u-stanzin';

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
}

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
