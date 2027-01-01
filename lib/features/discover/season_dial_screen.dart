import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'season_bar.dart';
import 'season_data.dart';
import 'season_dial.dart';
import 'season_ring.dart';
import 'season_stones.dart';
import 'trek_status.dart';

/// The year under a thumb: turn it, and see what each month is good for.
class SeasonDialScreen extends ConsumerStatefulWidget {
  const SeasonDialScreen({super.key});

  @override
  ConsumerState<SeasonDialScreen> createState() => _SeasonDialScreenState();
}

class _SeasonDialScreenState extends ConsumerState<SeasonDialScreen>
    with SingleTickerProviderStateMixin {
  late final int _now = ref.read(todayProvider).month;
  late final _year = YearTurn(vsync: this, month: _now);
  late int _month = _now;
  final _scroll = ScrollController();
  bool _all = false;

  /// Whether the wheel has left the screen, and the month's arrows are about to.
  bool _gone = false;

  static const _few = 4;
  static const double _underWheel = 14;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scrolled);
    _year.at.addListener(() {
      if (_year.month == _month) return;
      Haptics.tick();
      setState(() {
        _month = _year.month;
        _all = false;
      });
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _year.dispose();
    super.dispose();
  }

  double _dialSize(BuildContext context) => math.min(MediaQuery.sizeOf(context).width - 20, 390);

  /// How far the wheel's top stands below the clock, for the sun on its rim.
  double _sky(BuildContext context) => _dialSize(context) / 2 * SeasonRing.sunGlow;

  void _scrolled() {
    final wheel = _sky(context) + _dialSize(context) + _underWheel;
    final gone = _scroll.offset > wheel - SeasonBar.height;
    if (gone != _gone) setState(() => _gone = gone);
  }

  void _step(int months) => _year.step(months, still: Motion.reduced(context));

  @override
  Widget build(BuildContext context) {
    final treks = [...ref.watch(liveTreksProvider)]..sort(_standing);
    final best = treks.where((trek) => trek.isInSeason(_month)).toList();
    final shut = best.where((trek) => shutNote(trek) != null).length;
    final avoid = treks.where((trek) => trek.avoidMonths.contains(_month)).toList();
    final size = _dialSize(context);
    final inset = MediaQuery.paddingOf(context);
    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverList.list(
                children: [
                  SizedBox(height: inset.top + _sky(context)),
                  Center(
                    child: Ascend(
                      child: Semantics(
                        slider: true,
                        label: 'Month',
                        value: monthInWords(_month),
                        increasedValue: monthInWords(_month % 12 + 1),
                        decreasedValue: monthInWords((_month - 2) % 12 + 1),
                        onIncrease: () => _step(1),
                        onDecrease: () => _step(-1),
                        child: SeasonDial(
                          year: _year,
                          counts: treksByMonth(treks),
                          now: _now,
                          size: size,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: _underWheel),
                  Padding(
                    padding: Space.pageOf(context),
                    child: _MonthWords(month: _month, onStep: _step),
                  ),
                  Padding(
                    padding: Space.pageOf(context),
                    child: SectionTitle(
                      'Best in ${Format.month(_month)}',
                      padding: const EdgeInsets.only(top: 26, bottom: 2),
                    ),
                  ),
                  Padding(
                    padding: Space.pageOf(context).copyWith(bottom: 14),
                    child: Text(_bestInWords(best.length, shut), style: Type.small.soft(context)),
                  ),
                  SeasonStones(treks: treks, turn: _year.at),
                  if (avoid.isNotEmpty) ..._notNow(context, avoid),
                  SizedBox(height: 32 + inset.bottom),
                ],
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SeasonBar(month: _month, gone: _gone, onStep: _step),
          ),
        ],
      ),
    );
  }

  /// Those you cannot walk at all stand last, whatever the month.
  static int _standing(Trek a, Trek b) {
    int last(Trek trek) => shutNote(trek) == null ? 0 : 1;
    final order = last(a) - last(b);
    return order != 0 ? order : a.name.compareTo(b.name);
  }

  static String _bestInWords(int count, int shut) => [
    Format.plural(count, 'trek'),
    if (shut > 0) '$shut of them closed or restricted for now',
  ].join(', ');

  List<Widget> _notNow(BuildContext context, List<Trek> avoid) => [
    Padding(padding: Space.pageOf(context), child: SectionTitle('Not in ${Format.month(_month)}')),
    for (final trek in _all ? avoid : avoid.take(_few))
      Padding(
        padding: Space.pageOf(context),
        child: TrekLine(trek: trek, detail: avoidReason(trek, _month)),
      ),
    Padding(
      padding: Space.pageOf(context).copyWith(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_all && avoid.length > _few) ...[
            QuietButton(
              label: 'Show ${avoid.length - _few} more',
              onPressed: () => setState(() => _all = true),
            ),
            const SizedBox(height: 14),
          ],
          Text(
            'Snow, rain and temperatures are typical for the month, not a forecast.',
            style: Type.caption.soft(context),
          ),
        ],
      ),
    ),
  ];
}

/// The month, its season, and what that is like in the mountains.
class _MonthWords extends StatelessWidget {
  const _MonthWords({required this.month, required this.onStep});

  final int month;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ritu = Ritu.of(month);
    final light = daylightIn(month);
    return Column(
      children: [
        Row(
          children: [
            RoundAction(
              icon: Icons.chevron_left_rounded,
              label: 'Month before',
              onPressed: () => onStep(-1),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _swap(
                month,
                Column(
                  children: [
                    Semantics(
                      header: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(Format.month(month), style: Type.display.ink(context)),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: ritu.devanagari,
                              style: Type.hindi(19, weight: 640).copyWith(color: c.sunInk),
                            ),
                            TextSpan(
                              text: '  ${ritu.label}, ${ritu.english.toLowerCase()}',
                              style: Type.heading.vary(weight: 500).soft(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            RoundAction(
              icon: Icons.chevron_right_rounded,
              label: 'Month after',
              onPressed: () => onStep(1),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _swap(
          ritu,
          Text(rituLine(ritu), textAlign: TextAlign.center, style: Type.body.ink(context)),
        ),
        const SizedBox(height: 8),
        Text(
          '${light.inHours} h ${light.inMinutes % 60} min of daylight in Garhwal',
          textAlign: TextAlign.center,
          style: Type.small.soft(context),
        ),
      ],
    );
  }

  /// Fades from one text to the next, and makes room for it.
  Widget _swap(Object key, Widget child) => Grow(
    child: AnimatedSwitcher(
      duration: Motion.base,
      transitionBuilder: plainFade,
      reverseDuration: Motion.quick,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          for (final old in previous) Positioned(top: 0, left: 0, right: 0, child: old),
          ?current,
        ],
      ),
      child: KeyedSubtree(
        key: ValueKey(key),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}
