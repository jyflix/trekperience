import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_stone.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'day_stones.dart';
import 'outings.dart';
import 'season_data.dart';
import 'trek_status.dart';

/// One long weekend: its days in the country they could be spent in, and what
/// can be walked.
class LongWeekend extends ConsumerStatefulWidget {
  const LongWeekend({
    required this.free,
    required this.fromGround,
    required this.onSeen,
    super.key,
  });

  final Break free;
  final bool fromGround;
  final VoidCallback onSeen;

  @override
  ConsumerState<LongWeekend> createState() => _LongWeekendState();
}

class _LongWeekendState extends ConsumerState<LongWeekend> {
  static const _few = 3, _land = 168.0;

  late final bool _rises = widget.fromGround;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    widget.onSeen();
  }

  @override
  Widget build(BuildContext context) {
    final free = widget.free;
    final treks = ref.watch(liveTreksProvider);
    final outings = outingsIn(free, treks, (trek) => ref.watch(openDatesProvider(trek.id)));
    final moon = free.holidays.any((off) => off.holiday.followsMoon);
    final shown = _all ? outings : outings.take(_few).toList();
    final more = outings.length - _few;
    final open = outings.where((outing) => warningOf(outing.trek, free) == null).length;
    final almost = open < _few ? oneDayShortOf(free, treks) : const <Trek>[];

    return Padding(
      padding: const EdgeInsets.only(bottom: 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Gutter(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        container: true,
                        header: true,
                        child: SnugText(free.name, lines: null, style: Type.title.ink(context)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${Format.day(free.from)} to ${Format.day(free.to)}',
                        style: Type.body.soft(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                RollingNumber(
                  free.length,
                  style: Type.figure(38).ink(context),
                  suffix: ' days',
                  suffixStyle: Type.figure(17, weight: 560).soft(context),
                  semanticsLabel: Format.days(free.length),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: _land + DayStones.wordsHeight(context),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _land,
                  child: _Land(scene: outings.firstOrNull?.trek.scene ?? sceneOf(free.from.month)),
                ),
                Positioned.fill(
                  child: DayStones(free: free, fromGround: _rises),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _Gutter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Grow(
                  alignment: Alignment.topLeft,
                  child: Text(leaveLine(free), style: Type.bodyStrong.ink(context)),
                ),
                if (moon) ...[
                  const SizedBox(height: 4),
                  Text(
                    'This holiday follows the moon and can still move by a day.',
                    style: Type.small.soft(context),
                  ),
                ],
                const SizedBox(height: 8),
                Grow(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final outing in shown)
                        _OutingLine(free, outing, key: ValueKey(outing.trek.id)),
                    ],
                  ),
                ),
                if (outings.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Nothing on our list is in season and short enough for these days.',
                      style: Type.body.soft(context),
                    ),
                  ),
                if (almost.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'One more day would fit ${Format.list([for (final trek in almost) trek.name], 'or')}.',
                      style: Type.small.soft(context),
                    ),
                  ),
                if (more > 0) ...[
                  const SizedBox(height: 8),
                  QuietButton(
                    label: _all ? 'Show fewer' : 'Show $more more',
                    expand: true,
                    onPressed: () => setState(() => _all = !_all),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What to ask for, in a sentence.
@visibleForTesting
String leaveLine(Break free) {
  final asked = free.leave;
  if (asked.isEmpty) return 'No leave needed.';
  if (asked.length == 1) return 'Take ${Format.fullDay(asked.single)} off.';
  final byMonth = <int, List<DateTime>>{};
  for (final day in asked) {
    byMonth.putIfAbsent(day.month, () => []).add(day);
  }
  final parts = [
    for (final MapEntry(key: month, value: days) in byMonth.entries)
      '${Format.list([for (final day in days) '${day.day}'])} ${Format.month(month)}',
  ];
  return 'Take ${Format.list(parts)} off.';
}

class _Gutter extends StatelessWidget {
  const _Gutter({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: Space.pageOf(context), child: child);
}

class _OutingLine extends ConsumerWidget {
  const _OutingLine(this.free, this.outing, {super.key});

  final Break free;
  final Outing outing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:trek, :date) = outing;
    final warning = warningOf(trek, free);
    return TrekLine(
      trek: trek,
      detail: date == null
          ? '${trek.state}  ·  ${useOf(free, trek)}'
          : '${trek.state}  ·  ${Format.days(trek.days)}. A group leaves on '
                '${Format.day(date.batch.start)}, ${Format.plural(date.seats, 'seat')} left',
      trailing: warning == null
          ? Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint)
          : Tag(warning.text, tone: warning.tone),
    );
  }
}

/// The country of the first trek that fits. It slides a little as the page
/// goes by.
class _Land extends StatelessWidget {
  const _Land({required this.scene});

  final SceneSpec scene;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRect(
      child: AnimatedSwitcher(
        duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
        transitionBuilder: plainFade,
        layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
        child: Builder(
          key: ValueKey(scene),
          builder: (context) => Flow(
            delegate: _Slide(
              Scrollable.of(context).position,
              context,
              still: Motion.reduced(context),
            ),
            children: [Diorama(scene: scene, alive: false)],
          ),
        ),
      ),
    ),
  );
}

class _Slide extends FlowDelegate {
  _Slide(this.scroll, this.land, {required this.still}) : super(repaint: still ? null : scroll);

  final ScrollPosition scroll;
  final BuildContext land;
  final bool still;

  static const _spare = 46.0;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth, height: constraints.maxHeight + _spare);

  @override
  void paintChildren(FlowPaintingContext context) {
    var way = .5;
    if (!still) {
      final view = scroll.context.notificationContext?.findRenderObject();
      final box = land.findRenderObject();
      if (view is RenderBox && box is RenderBox && box.attached) {
        final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
        way = clamp01((top + context.size.height) / (view.size.height + context.size.height));
      }
    }
    context.paintChild(0, transform: Matrix4.translationValues(0, -_spare * way, 0));
  }

  @override
  bool shouldRepaint(_Slide old) => old.scroll != scroll || old.still != still || old.land != land;
}
