import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/data/store/prepare.dart';
import 'package:trekperience/features/prepare/permits_screen.dart';

import '../support/app.dart';

Future<void> frames(WidgetTester tester, String name, List<int> at) async {
  var now = 0;
  for (final ms in at) {
    while (now < ms) {
      await tester.pump(const Duration(milliseconds: 20));
      now += 20;
    }
    await shoot(tester, '${name}_$ms');
  }
}

void packEssentials(ProviderContainer container, String trek, {int butLast = 0}) {
  final list = container.read(packingListProvider(trek)).where((g) => g.essential).toList();
  final packing = container.read(packingProvider(trek).notifier);
  final done = container.read(packingProvider(trek)).packed;
  for (final gear in list.take(list.length - butLast)) {
    if (!done.contains(gear.id)) packing.toggle(gear.id);
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('permits', (tester) async {
    await pumpScreen(tester, const PermitsScreen(trekId: 'brahmatal'));
    await shoot(tester, 'prepare_permits');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -120));
    await letSettle(tester);
    await tester.tap(find.text('Forest entry permit'));
    await tester.pump();
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 300));
    await frames(tester, 'prepare_permit_up', [200, 400, 700, 1100, 1900, 3200]);
    await letSettle(tester, 3);
    await shoot(tester, 'prepare_permit_open');
  });
  testWidgets('permits many', (tester) async {
    await pumpScreen(tester, const PermitsScreen(trekId: 'triund'));
    await shoot(tester, 'prepare_permits_triund');
  });
  testWidgets('permits closed', (tester) async {
    await pumpScreen(tester, const PermitsScreen(trekId: 'chadar'), dark: true);
    await shoot(tester, 'prepare_permits_chadar');
  });
  testWidgets('permits none', (tester) async {
    await pumpScreen(tester, const PermitsScreen(trekId: 'gokarna-coast'));
    await shoot(tester, 'prepare_permits_gokarna');
  });
}
