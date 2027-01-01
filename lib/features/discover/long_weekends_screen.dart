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
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart' show StonePaint;
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/catalog/holidays_data.dart';
import '../../data/store/long_weekends.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'day_stones.dart';
import 'outings.dart';
import 'season_data.dart';
import 'trek_status.dart';

/// Which public holidays join up with a weekend, and what can be walked in the
/// days they make. Every day of leave somebody is ready to give raises another
/// stone in the row.
class LongWeekendsScreen extends ConsumerStatefulWidget {
  const LongWeekendsScreen({super.key});

  @override
  ConsumerState<LongWeekendsScreen> createState() => _LongWeekendsScreenState();
}

/// A long weekend on the page. It stays the same one while its days change.
class _Stretch {
  _Stretch(this.free);

  Break free;

  /// Its stones rise once, when it first comes into sight.
  bool seen = false;
}

class _LongWeekendsScreenState extends ConsumerState<LongWeekendsScreen> {
  final _list = GlobalKey<SliverAnimatedListState>();
  int _leave = 1;
  late final List<_Stretch> _shown = [
    for (final free in ref.read(longWeekendsProvider(_leave))) _Stretch(free),
  ];

  void _giveLeave(int days) {
    setState(() => _leave = days);
    _change(ref.read(longWeekendsProvider(days)));
  }

  /// Lets what is over go, makes room for what is new, and lets the rest grow
  /// or shrink where it stands.
  void _change(List<Break> next) {
    final list = _list.currentState!;
    final pace = Motion.reduced(context) ? Duration.zero : Motion.settle;
    final now = <_Stretch?>[];
    for (final free in next) {
      now.add(_shown.where((old) => !now.contains(old) && old.free.meets(free)).firstOrNull);
    }
    for (var i = _shown.length - 1; i >= 0; i--) {
      if (now.contains(_shown[i])) continue;
      final gone = _shown.removeAt(i);
      list.removeItem(
        i,
        (context, size) => IgnorePointer(child: _item(gone, size)),
        duration: pace,
      );
    }
    setState(() {
      for (final (i, free) in next.indexed) {
        if (now[i] case final same?) {
          same.free = free;
        } else {
          _shown.insert(i, _Stretch(free));
          list.insertItem(i, duration: pace);
        }
      }
    });
  }

  Widget _item(_Stretch stretch, Animation<double> size) => SizeTransition(
    key: ObjectKey(stretch),
    sizeFactor: CurvedAnimation(parent: size, curve: Motion.cross),
    alignment: Alignment.topCenter,
    child: FadeTransition(
      opacity: size,
      child: _LongWeekend(
        free: stretch.free,
        fromGround: !stretch.seen,
        onSeen: () => stretch.seen = true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(longWeekendsProvider(_leave), (_, next) => _change(next));
    final free = ref.watch(longWeekendsProvider(_leave));
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const TrailBar(title: 'Long weekends'),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, 30),
              child: _Ask(free: free, leave: _leave, onLeave: _giveLeave),
            ),
          ),
          SliverAnimatedList(
            key: _list,
            initialItemCount: _shown.length,
            findChildIndexCallback: (key) {
              final at = _shown.indexOf((key as ObjectKey).value! as _Stretch);
              return at < 0 ? null : at;
            },
            itemBuilder: (context, i, size) => _item(_shown[i], size),
          ),
          if (free.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: Space.gutter),
                child: EmptyState(
                  title: 'None without leave',
                  message: 'Give a day of leave and see which days join up.',
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                Space.gutter,
                0,
                Space.gutter,
                32 + MediaQuery.paddingOf(context).bottom,
              ),
              child: const _AboutTheDates(),
            ),
          ),
        ],
      ),
    );
  }
}

/// What someone gives, and what they get for it.
class _Ask extends ConsumerWidget {
  const _Ask({required this.free, required this.leave, required this.onLeave});

  final List<Break> free;
  final int leave;
  final ValueChanged<int> onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = free.fold(0, (sum, one) => sum + one.length);
    final given = free.fold(0, (sum, one) => sum + one.leave.length);
    final saturdays = ref.watch(settingsProvider.select((s) => s.worksSaturdays));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: SnugText('Long weekends', lines: null, style: Type.display.ink(context)),
        ),
        const SizedBox(height: 8),
        Text(
          'Public holidays that join up with a weekend, and the treks that fit into them.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 22),
        Text('Leave you can take each time', style: Type.label.ink(context)),
        const SizedBox(height: 9),
        Segments<int>(
          options: const {0: 'None', 1: '1 day', 2: '2 days', 3: '3 days'},
          value: leave,
          onChanged: onLeave,
        ),
        const SizedBox(height: 10),
        PickChip(
          label: 'I work on Saturdays',
          picked: saturdays,
          icon: Icons.work_outline_rounded,
          onTap: () => ref
              .read(settingsProvider.notifier)
              .change((settings) => settings.copyWith(worksSaturdays: !saturdays)),
        ),
        const SizedBox(height: 24),
        MergeSemantics(
          child: Wrap(
            spacing: 34,
            runSpacing: 12,
            children: [
              _Sum(days, days == 1 ? 'day off' : 'days off in 12 months'),
              _Sum(given, given == 1 ? 'of them is leave' : 'of them leave'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Key(),
      ],
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.value, this.words);

  final int value;
  final String words;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      RollingNumber(value, from: 0, style: Type.figure(44).ink(context)),
      const SizedBox(height: 3),
      Text(words, style: Type.small.soft(context)),
    ],
  );
}

/// What the caps mean.
class _Key extends StatelessWidget {
  const _Key();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 8,
    children: [
      for (final why in FreeBy.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20,
              height: 15,
              decoration: BoxDecoration(
                color: DayPaint.of(why),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(10),
                  bottom: Radius.circular(2),
                ),
              ),
              child: switch (DayPaint.iconOf(why)) {
                final icon? => Icon(
                  icon,
                  size: 12,
                  color: why == FreeBy.leave ? StonePaint.ink : StonePaint.white,
                ),
                null => null,
              },
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(switch (why) {
                FreeBy.weekend => 'Weekend',
                FreeBy.holiday => 'Holiday',
                FreeBy.leave => 'Leave',
              }, style: Type.smallStrong.soft(context)),
            ),
          ],
        ),
    ],
  );
}

/// One long weekend: its days in the country they could be spent in, and what
/// can be walked.
class _LongWeekend extends ConsumerStatefulWidget {
  const _LongWeekend({required this.free, required this.fromGround, required this.onSeen});

  final Break free;
  final bool fromGround;
  final VoidCallback onSeen;

  @override
  ConsumerState<_LongWeekend> createState() => _LongWeekendState();
}

class _LongWeekendState extends ConsumerState<_LongWeekend> {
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
    final open = outings.where((outing) => shutNote(outing.trek) == null).length;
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
    child: child,
  );
}

class _OutingLine extends ConsumerWidget {
  const _OutingLine(this.free, this.outing, {super.key});

  final Break free;
  final Outing outing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:trek, :date) = outing;
    final shut = shutNote(trek);
    return TrekLine(
      trek: trek,
      detail: date == null
          ? '${trek.state}  ·  ${useOf(free, trek)}'
          : '${trek.state}  ·  ${Format.days(trek.days)}. A group leaves on '
                '${Format.day(date.batch.start)}, ${Format.plural(date.seats, 'seat')} left',
      trailing: shut == null
          ? Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint)
          : Tag(shut.text, tone: shut.tone),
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

class _AboutTheDates extends StatelessWidget {
  const _AboutTheDates();

  @override
  Widget build(BuildContext context) {
    final style = Type.small.soft(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('About these dates'),
        Text(
          'They come from the central government’s list for $lastFullYear, as several sites print '
          'it, and were checked on ${Format.date(DateTime.parse(holidaysCheckedOn))}. States, banks '
          'and companies keep their own lists, so look at yours before you book.',
          style: style,
        ),
        const SizedBox(height: 10),
        Text(
          'For ${lastFullYear + 1} there are only the holidays that never move. The full list '
          'comes out in the summer before.',
          style: style,
        ),
        const SizedBox(height: 10),
        Text(
          'The days of a trek are the days in its plan. Getting to the start and home again comes '
          'on top.',
          style: style,
        ),
      ],
    );
  }
}
