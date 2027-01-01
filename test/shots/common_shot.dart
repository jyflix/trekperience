import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/announcement_banner.dart';
import 'package:trekperience/common/person.dart';
import 'package:trekperience/common/stone_rail.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/common/weather_glyph.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/data/weather/weather.dart';

import '../support/app.dart';

class _Sampler extends ConsumerWidget {
  const _Sampler();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final treks = ref.watch(liveTreksProvider);
    final users = ref.watch(usersProvider).take(3);
    return TabPage(
      title: 'Parts',
      lede: 'What the screens are made of.',
      slivers: [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: SectionTitle('In season now'),
          ),
        ),
        SliverToBoxAdapter(
          child: StoneRail(
            treks: treks,
            noteFor: (t) => t == treks.first ? (text: '3 seats left', tone: Tone.warn) : null,
          ),
        ),
      ],
      children: [
        const Announcements(),
        TrekFacts(trek: treks.first),
        const SectionTitle('Lines', action: 'See all'),
        RowGroup(
          children: [for (final t in treks.take(3)) TrekLine(trek: t, onTap: () {})],
        ),
        const SectionTitle('People'),
        RowGroup(
          children: [for (final u in users) PersonRow(user: u, onTap: () {})],
        ),
      ],
    );
  }
}

void main() {
  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'day';
    testWidgets('parts $mode', (tester) async {
      await pumpScreen(tester, const _Sampler(), dark: dark);
      await shoot(tester, 'parts_$mode');
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -700));
      await letSettle(tester);
      await shoot(tester, 'parts_${mode}_rail');
    });
  }

  testWidgets('parts small and large type', (tester) async {
    await pumpScreen(tester, const _Sampler(), size: const Size(320, 640), textScale: 1.6);
    await shoot(tester, 'parts_small');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -1500));
    await letSettle(tester);
    await shoot(tester, 'parts_small_rail');
  });

  testWidgets('weather glyphs', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Center(
          child: Wrap(
            spacing: 24,
            runSpacing: 24,
            children: [
              for (final kind in WeatherKind.values)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [WeatherGlyph(kind, size: 64), Text(kind.label)],
                ),
              const WeatherGlyph(WeatherKind.clear, size: 64, night: true),
              const WeatherGlyph(WeatherKind.partly, size: 64, night: true),
            ],
          ),
        ),
      ),
    );
    await shoot(tester, 'glyphs');
  });
}
