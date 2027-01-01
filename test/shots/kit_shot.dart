import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/map/india_map.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/travel.dart';
import 'package:trekperience/core/theme/palette.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/theme/type.dart';
import 'package:trekperience/core/ui/charts.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/ui/elevation_profile.dart';
import 'package:trekperience/core/ui/layout.dart';
import 'package:trekperience/core/ui/milestone.dart';
import 'package:trekperience/domain/role.dart';

import '../support/shot.dart';

// Run with: flutter test test/shots/kit_shot.dart
// Lays the whole kit out on long pages, day and dark, to build/shots/kit_*.png.

const _points = [
  (km: 0.0, altitudeM: 1950.0, name: 'Sankri'),
  (km: 4.0, altitudeM: 2770.0, name: 'Juda ka Talab'),
  (km: 8.0, altitudeM: 3430.0, name: 'Base camp'),
  (km: 11.0, altitudeM: 3810.0, name: 'Kedarkantha'),
  (km: 15.0, altitudeM: 2800.0, name: 'Hargaon'),
  (km: 20.0, altitudeM: 1950.0, name: 'Sankri'),
];

final _pins = [
  for (final (id, lat, lng, color) in [
    ('Kedarkantha', 31.02, 78.17, Color(0xFFFFC426)),
    ('Har Ki Dun', 31.14, 78.43, Color(0xFFFFC426)),
    ('Valley of Flowers', 30.73, 79.6, Color(0xFFFFC426)),
    ('Hampta', 32.26, 77.36, Color(0xFFFFC426)),
    ('Triund', 32.26, 76.35, Color(0xFF2E9160)),
    ('Great Lakes', 34.4, 75.1, Color(0xFFFFC426)),
    ('Chadar', 34.1, 77.2, Color(0xFFC21E3A)),
    ('Goechala', 27.6, 88.18, Color(0xFFFFC426)),
    ('Sandakphu', 27.1, 88.0, Color(0xFFFFC426)),
    ('Dzükou', 25.55, 94.08, Color(0xFF2E9160)),
    ('Root bridge', 25.25, 91.67, Color(0xFF2E9160)),
    ('Kalsubai', 19.6, 73.71, Color(0xFF2E9160)),
    ('Rajmachi', 18.83, 73.4, Color(0xFF2E9160)),
    ('Kudremukh', 13.13, 75.27, Color(0xFFFFC426)),
    ('Gokarna', 14.52, 74.31, Color(0xFF2E9160)),
    ('Meesapulimala', 10.1, 77.2, Color(0xFFFFC426)),
    ('Saddle Peak', 13.16, 93.0, Color(0xFFFFC426)),
  ])
    MapPin(id: id, lat: lat, lng: lng, color: color, label: id, pulse: id == 'Chadar'),
];

void main() {
  setUpAll(loadFonts);

  Widget wrap(ThemeData theme, Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Scaffold(body: SafeArea(child: child)),
  );

  for (final (mode, theme) in [('day', TrailTheme.day), ('dark', TrailTheme.dark)]) {
    testWidgets('stones and controls, $mode', (tester) async {
      usePhone(tester, size: const Size(430, 1500));
      await tester.pumpWidget(wrap(theme, const _Controls()));
      await tester.pump(const Duration(seconds: 2));
      await shoot(tester, 'kit_controls_$mode');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('charts and map, $mode', (tester) async {
      usePhone(tester, size: const Size(430, 1560));
      await tester.pumpWidget(wrap(theme, const _Charts()));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shoot(tester, 'kit_charts_$mode');
      await tester.pumpWidget(const SizedBox());
    });
  }
}

class _Controls extends StatelessWidget {
  const _Controls();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 14,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            for (final r in Role.values)
              RoadStone(
                cap: r.cap,
                width: 66,
                seed: r.index + 2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      r.label.split(' ').last,
                      style: Type.caption.copyWith(color: StonePaint.ink),
                    ),
                    Text('${r.index + 1}', style: Type.figure(24).copyWith(color: StonePaint.ink)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            RoadStone(
              cap: Role.member.cap,
              width: 150,
              onCap: Text('NH 7', style: Type.figure(20).copyWith(color: const Color(0xFF1C1500))),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('केदारकंठा', style: Type.hindi(19).copyWith(color: StonePaint.ink)),
                  Text('Kedarkantha', style: Type.heading.copyWith(color: StonePaint.ink)),
                  Text('3,810', style: Type.figure(38).copyWith(color: StonePaint.ink)),
                ],
              ),
            ),
            const SizedBox(width: 22),
            RoadStone(
              cap: Role.member.cap,
              unpainted: true,
              width: 104,
              child: Text(
                '5,000',
                style: Type.figure(28).copyWith(color: context.palette.inkFaint),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            for (final r in Role.values) ...[
              Avatar(
                initials: ['IR', 'AD', 'SD', 'MN', 'KM'][r.index],
                role: r,
                size: 30.0 + r.index * 4,
              ),
              const SizedBox(width: 10),
            ],
            AvatarStack(
              people: [for (var i = 0; i < 9; i++) (initials: 'A$i', role: Role.values[i % 3 + 1])],
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            for (var i = 1; i <= 4; i++) ...[
              Peaks(level: i, height: 20),
              const SizedBox(width: 22),
            ],
          ],
        ),
        const SizedBox(height: 18),
        const SeasonStrip(best: [12, 1, 2, 3, 4], avoid: [7, 8], now: 1),
        const SizedBox(height: 18),
        SunButton(label: 'Book this trek', onPressed: () {}),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            QuietButton(label: 'Pack', icon: Icons.backpack_outlined, onPressed: () {}),
            QuietButton(label: 'Cancel', danger: true, onPressed: () {}),
            RoundAction(icon: Icons.favorite_border_rounded, label: 'Save', onPressed: () {}),
            RoundAction(
              icon: Icons.notifications_none_rounded,
              label: 'Notices',
              badge: 3,
              onPressed: () {},
            ),
            PickChip(label: 'Easy', picked: true, onTap: () {}),
            PickChip(label: 'Himalaya', picked: false, icon: Icons.terrain_rounded, onTap: () {}),
          ],
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Tag('In season', tone: Tone.good, icon: Icons.check_rounded),
            Tag('3 seats left', tone: Tone.warn),
            Tag('Closed', tone: Tone.danger),
            Tag('Live weather', tone: Tone.info),
            Tag('New', tone: Tone.sun),
            Tag('5 days'),
          ],
        ),
        const SizedBox(height: 14),
        Segments<int>(
          options: const {0: 'List', 1: 'Map', 2: 'Season'},
          value: 1,
          onChanged: (_) {},
        ),
        const SizedBox(height: 14),
        const Entry(
          label: 'Mobile number',
          prefix: '+91  ',
          hint: '98765 43210',
          help: 'We only use it for your trip.',
        ),
        const SizedBox(height: 14),
        RowGroup(
          children: [
            TrailRow(
              icon: Icons.medical_information_outlined,
              title: 'Health note',
              detail: 'Blood group B+, no medicines',
              onTap: () {},
            ),
            TrailRow(
              leading: const Avatar(initials: 'SD', role: Role.leader),
              title: 'Stanzin Dolma',
              detail: 'Trek leader, Leh',
              trailing: CountStepper(value: 2, onChanged: (_) {}),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SlideToConfirm(label: 'Slide to pay ₹9,450', onConfirmed: () async => true),
        const SizedBox(height: 16),
        const Center(child: TrailLoader(label: 'Reading the weather')),
      ],
    ),
  );
}

class _Charts extends StatelessWidget {
  const _Charts();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 420,
          child: IndiaMap(pins: _pins, selected: 'Goechala', interactive: false),
        ),
        Row(
          children: [
            SizedBox(
              width: 96,
              height: 112,
              child: IndiaMap(
                pins: _pins.sublist(0, 1),
                lit: const {'ut'},
                interactive: false,
                padding: const EdgeInsets.all(4),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 200,
                child: IndiaMap(
                  pins: _pins,
                  interactive: false,
                  focus: (lat: 31.2, lng: 78.2, zoom: 4.5),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ElevationProfile(points: _points, progress: ValueNotifier(.42)),
        const SizedBox(height: 18),
        ColumnChart(
          bars: [
            for (final (i, v) in [4.0, 7.0, 3.0, 9.0, 12.0, 8.0].indexed)
              (label: ['Aug', 'Sep', 'Oct', 'Nov', 'Dec', 'Jan'][i], value: v, display: '₹${v}L'),
          ],
        ),
        const SizedBox(height: 18),
        RankedBars(
          rows: [
            for (final (n, v) in [
              ('Kedarkantha', 42.0),
              ('Kashmir Great Lakes', 31.0),
              ('Hampta Pass', 18.0),
            ])
              (label: n, value: v, display: '${v.round()}'),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            RingGauge(
              value: .72,
              size: 110,
              child: Text('72%', style: Type.figure(26).ink(context)),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: SizedBox(
                height: 60,
                child: Sparkline(values: const [3, 5, 4, 8, 7, 11, 9, 14]),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
