import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/whole_app.dart';

/// What is kept between two frames must not keep the colours of the day: laid
/// out words, the land of the map, milestones, the sheet of a boarding pass.
void main() {
  setUpAll(loadFonts);

  for (final (role, pages) in [
    (Role.member, [Routes.home, Routes.explore, Routes.route('triund'), Routes.pass('bk-6')]),
    (Role.organiser, [Routes.batches]),
    (Role.admin, [Routes.safety, Routes.home]),
  ]) {
    testWidgets('a page of the ${role.label} that is open at dusk turns dark as a whole', (
      tester,
    ) async {
      final app = await _start(tester, role, dark: false);
      final turned = <Uint8List>[];
      for (final page in pages) {
        app.turn('light');
        await app.show(page);
        app.turn('dark');
        await tester.runFast();
        turned.add(await tester.seen());
      }

      await tester.pumpWidget(const SizedBox());
      final other = await _start(tester, role, dark: true);
      for (final (i, page) in pages.indexed) {
        await other.show(page);
        final opened = await tester.seen();
        final off = [
          for (var at = 0; at < opened.length; at++)
            if (opened[at] != turned[i][at]) at,
        ];
        expect(off, hasLength(0), reason: page);
      }
    });
  }
}

Future<WholeApp> _start(WidgetTester tester, Role role, {required bool dark}) async {
  final app = await WholeApp.start(tester, as: accountOf(role), still: true, dark: dark);
  // Until the opening is over, it has the last word on where to go.
  await letSettle(tester, 3);
  return app;
}

extension on WholeApp {
  void turn(String mode) =>
      container.read(settingsProvider.notifier).change((s) => s.copyWith(themeMode: mode));

  Future<void> show(String page) async {
    await go(page);
    await tester.runFast();
    expect(at, page);
  }
}

extension on WidgetTester {
  /// As a phone with 120 pictures a second shows the next second and a half.
  Future<void> runFast() async {
    for (var i = 0; i < 180; i++) {
      await pump(const Duration(microseconds: 8333));
    }
  }

  Future<Uint8List> seen() async => (await runAsync(() async {
    final layer = binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(
      Offset.zero & view.physicalSize,
      pixelRatio: 1 / view.devicePixelRatio,
    );
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }))!;
}
