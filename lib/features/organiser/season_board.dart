import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/snug_text.dart';
import '../../core/ui/word_cache.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'departures.dart';
import 'season_painter.dart';
import 'season_rows.dart';

/// The organiser's year as a strip that slides under the finger. The week that
/// comes to rest in the milestone is the chosen one.
class SeasonBoard extends StatefulWidget {
  const SeasonBoard({
    required this.departures,
    required this.today,
    required this.onWeek,
    required this.onTrek,
    required this.onOpen,
    this.trekId,
    this.arriveAt,
    super.key,
  });

  final List<Departure> departures;
  final DateTime today;

  /// The day to slide to when the board first appears. Today when null.
  final DateTime? arriveAt;

  /// Called with the Monday of the week in the milestone. While the board
  /// travels by itself, that is the week it is going to, once.
  final ValueChanged<DateTime> onWeek;

  /// The trek whose line stays lit, or null for all.
  final String? trekId;
  final ValueChanged<String?> onTrek;
  final ValueChanged<Departure> onOpen;

  @override
  State<SeasonBoard> createState() => SeasonBoardState();
}

class SeasonBoardState extends State<SeasonBoard> with TickerProviderStateMixin {
  late SeasonSpan _span = SeasonSpan.of(widget.departures, widget.today);
  late List<SeasonRow> _rows = seasonRows(widget.departures);
  late final _week = ValueNotifier(_span.weekOf(widget.today));
  late final _scroll = ScrollController(initialScrollOffset: _offsetOf(_arriveFrom));
  late final _slid = _Slid(_scroll);
  late final _fill = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late final _filled = CurvedAnimation(parent: _fill, curve: const Interval(.3, 1));
  late final _focus = AnimationController(
    vsync: this,
    duration: Motion.base,
    value: widget.trekId == null ? 0 : 1,
  );
  final _words = WordCache();

  /// Stays while its light goes out.
  String? _lit;
  bool _byHand = false;
  bool _arrived = false;

  /// The week the page below was last told about.
  late DateTime _told = mondayOf(widget.arriveAt ?? widget.today);

  /// Counts the journeys the board makes by itself, so that one that was cut
  /// short by the next does not speak for it.
  int _journey = 0;
  bool _travelling = false;

  /// Where it was going when a finger came down on it.
  DateTime? _cutShort;

  /// 1 while the board comes in: it is as tall then as it will be when it has
  /// arrived, so that the page below holds still. 0 when it follows its rows.
  late final _steady = AnimationController(vsync: this, duration: Motion.base, value: 1);

  /// The board comes in from a few weeks ago.
  int get _arriveFrom => (_span.weekOf(widget.today) - 5).clamp(0, _span.weeks - 1);

  static double _offsetOf(int week) => week * BoardLayout.weekWidth;

  @override
  void initState() {
    super.initState();
    _lit = widget.trekId;
    _scroll.addListener(_weekPassed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrived) return;
    _arrived = true;
    final still = Motion.reduced(context);
    still ? _fill.value = 1 : _fill.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) travelTo(widget.arriveAt ?? widget.today, duration: Motion.grand);
    });
  }

  @override
  void didUpdateWidget(SeasonBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.departures != widget.departures || oldWidget.today != widget.today) {
      final monday = _span.weekStart(_week.value);
      _rows = seasonRows(widget.departures);
      _span = SeasonSpan.of(widget.departures, widget.today);
      final week = _span.weekOf(monday);
      if (_offsetOf(week) != _offsetOf(_week.value)) {
        // A batch before all others moves the start of the board.
        _week.value = week;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _scroll.jumpTo(_offsetOf(week));
        });
      }
    }
    if (oldWidget.trekId != widget.trekId) {
      if (widget.trekId != null) _lit = widget.trekId;
      widget.trekId == null ? _focus.reverse() : _focus.forward();
    }
  }

  @override
  void dispose() {
    _slid.dispose();
    _scroll.dispose();
    _week.dispose();
    _filled.dispose();
    _fill.dispose();
    _focus.dispose();
    _steady.dispose();
    _words.dispose();
    super.dispose();
  }

  /// Slides until the week of [day] stands in the milestone.
  Future<void> travelTo(DateTime day, {Duration? duration}) async {
    if (!_scroll.hasClients) return;
    final journey = ++_journey;
    _travelling = true;
    _tell(_span.weekOf(day));
    final target = _offsetOf(_span.weekOf(day)).clamp(0.0, _scroll.position.maxScrollExtent);
    final far = (target - _scroll.offset).abs();
    await _scroll.glideTo(
      target,
      duration: duration ?? Duration(milliseconds: (380 + far * .55).clamp(380, 1500).round()),
    );
    if (!mounted || journey != _journey) return;
    _travelling = false;
    _letGo();
    // A finger may have stopped it on the way.
    _tell(_week.value);
  }

  /// A finger that has only scrolled the page, and not slid the board, lets it go
  /// on.
  void _goOn() {
    if (_cutShort case final day? when !_byHand) travelTo(day);
    _cutShort = null;
  }

  void _letGo() {
    if (_steady.value > 0 && !_steady.isAnimating) _steady.reverse();
  }

  void _tell(int week) {
    final monday = _span.weekStart(week);
    if (monday == _told) return;
    _told = monday;
    widget.onWeek(monday);
  }

  void _step(int weeks) {
    Haptics.tick();
    travelTo(_span.weekStart((_span.weekOf(_told) + weeks).clamp(0, _span.weeks - 1)));
  }

  void _weekPassed() {
    final week = (_scroll.offset / BoardLayout.weekWidth).round().clamp(0, _span.weeks - 1);
    if (week == _week.value) return;
    _week.value = week;
    if (_byHand) Haptics.tick();
    if (!_travelling) _tell(week);
  }

  void _touch(BoardLayout layout, Offset at) {
    final hit = layout.hit(at, _scroll.offset);
    if (hit == null) return;
    Haptics.tap();
    if (hit.batch case final d?) {
      widget.onOpen(d);
    } else if (hit.next case final d?) {
      travelTo(d.batch.start);
    } else {
      _choose(hit.row);
    }
  }

  void _choose(SeasonRow row) => widget.onTrek(widget.trekId == row.trek.id ? null : row.trek.id);

  @override
  Widget build(BuildContext context) {
    final scale = clamp01(MediaQuery.textScalerOf(context).scale(100) / 100 - 1) * .5 + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: Space.pageOf(context),
          child: ValueListenableBuilder(
            valueListenable: _week,
            builder: (context, week, _) => _MonthLine(
              day: _span.weekStart(week).plusDays(3),
              today: widget.today,
              atToday: week == _span.weekOf(widget.today),
              onToday: () => travelTo(widget.today),
              onBack: week == 0 ? null : () => _step(-1),
              onForward: week == _span.weeks - 1 ? null : () => _step(1),
            ),
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final layout = BoardLayout(rows: _rows, span: _span, width: box.maxWidth, scale: scale);
            final arrived = layout.heightAt(
              _offsetOf(_span.weekOf(widget.arriveAt ?? widget.today)),
            );
            return AnimatedBuilder(
              animation: Listenable.merge([_scroll, _steady]),
              builder: (context, child) => SizedBox(
                height: lerp(layout.heightAt(_slid.value), arrived, _steady.value),
                child: child,
              ),
              child: _strip(context, layout),
            );
          },
        ),
      ],
    );
  }

  Widget _strip(BuildContext context, BoardLayout layout) => Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: SeasonPainter(
              layout: layout,
              offset: _slid,
              filled: _filled,
              focus: _focus,
              chosen: _lit,
              today: widget.today,
              palette: context.palette,
              words: _words,
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: ExcludeSemantics(
          child: NotificationListener<ScrollNotification>(
            onNotification: (note) {
              if (note is ScrollStartNotification) _byHand = note.dragDetails != null;
              if (note is ScrollEndNotification) _byHand = false;
              return true;
            },
            child: Listener(
              onPointerDown: (_) => _cutShort = _travelling ? _told : null,
              onPointerUp: (_) => _goOn(),
              onPointerCancel: (_) => _goOn(),
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                physics: const _WeekPhysics(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (tap) => _touch(layout, tap.localPosition - Offset(_scroll.offset, 0)),
                  child: SizedBox(width: layout.contentWidth, height: double.infinity),
                ),
              ),
            ),
          ),
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _week,
        builder: (context, week, _) => Stack(children: _spoken(layout, week)),
      ),
    ],
  );

  /// The board for somebody who listens to it: the week to move through, then
  /// a button for every trek.
  List<Widget> _spoken(BoardLayout layout, int week) {
    final monday = _span.weekStart(week);
    return [
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: layout.capHeight,
        child: Semantics(
          container: true,
          label: 'Season board',
          value: Format.range(monday, monday.plusDays(6)),
          increasedValue: Format.range(monday.plusDays(7), monday.plusDays(13)),
          decreasedValue: Format.range(monday.plusDays(-7), monday.plusDays(-1)),
          onIncrease: () => _step(1),
          onDecrease: () => _step(-1),
          child: const SizedBox.expand(),
        ),
      ),
      for (final place in layout.placed(_offsetOf(week)))
        Positioned(
          left: 0,
          right: 0,
          top: place.top,
          height: place.height,
          child: Semantics(
            container: true,
            button: true,
            selected: widget.trekId == place.row.trek.id,
            label: _inWords(place.row),
            onTap: () => _choose(place.row),
            child: const SizedBox.expand(),
          ),
        ),
    ];
  }

  static String _inWords(SeasonRow row) {
    final ahead = row.all.where((d) => d.isAhead).length;
    return ahead == 0
        ? row.trek.name
        : '${row.trek.name}, ${Format.plural(ahead, 'batch', 'batches')} ahead';
  }
}

/// Which month the milestone stands in, and the buttons that do what a drag
/// does.
class _MonthLine extends StatelessWidget {
  const _MonthLine({
    required this.day,
    required this.today,
    required this.atToday,
    required this.onToday,
    required this.onBack,
    required this.onForward,
  });

  final DateTime day, today;
  final bool atToday;
  final VoidCallback onToday;
  final VoidCallback? onBack, onForward;

  @override
  Widget build(BuildContext context) {
    final ritu = Ritu.of(day.month);
    return Row(
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: Motion.base,
            switchInCurve: Motion.ascend,
            switchOutCurve: Motion.descend,
            transitionBuilder: plainFade,
            layoutBuilder: (now, before) =>
                Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
            child: Column(
              key: ValueKey((day.year, day.month)),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: SnugText(
                    day.year == today.year
                        ? Format.month(day.month)
                        : '${Format.month(day.month)} ${day.year}',
                    style: Type.title.ink(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${ritu.label}, ${ritu.english.toLowerCase()}',
                  style: Type.small.soft(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        AnimatedOpacity(
          opacity: atToday ? 0 : 1,
          duration: Motion.quick,
          child: RoundAction(
            icon: Icons.today_outlined,
            label: 'Back to this week',
            onPressed: atToday ? null : onToday,
          ),
        ),
        const SizedBox(width: 6),
        RoundAction(icon: Icons.chevron_left_rounded, label: 'The week before', onPressed: onBack),
        const SizedBox(width: 6),
        RoundAction(
          icon: Icons.chevron_right_rounded,
          label: 'The week after',
          onPressed: onForward,
        ),
      ],
    );
  }
}

/// The offset of a scroll view, readable before it has been laid out.
class _Slid extends ChangeNotifier implements ValueGetterListenable {
  _Slid(this._scroll) {
    _scroll.addListener(notifyListeners);
  }

  final ScrollController _scroll;

  @override
  double get value => _scroll.hasClients && _scroll.position.hasPixels
      ? _scroll.offset
      : _scroll.initialScrollOffset;

  @override
  void dispose() {
    _scroll.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Comes to rest on a Monday, however hard it was thrown.
class _WeekPhysics extends ScrollPhysics {
  const _WeekPhysics({super.parent});

  @override
  _WeekPhysics applyTo(ScrollPhysics? ancestor) => _WeekPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final min = position.minScrollExtent, max = position.maxScrollExtent;
    if (position.outOfRange || velocity <= 0 && position.pixels <= min) {
      return super.createBallisticSimulation(position, velocity);
    }
    const week = BoardLayout.weekWidth;
    final free = FrictionSimulation(.06, position.pixels, velocity).finalX;
    final rest = ((free / week).round() * week).clamp(min, max);
    final tolerance = toleranceFor(position);
    if ((rest - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      SpringDescription.withDampingRatio(mass: 1, stiffness: 90, ratio: 1.05),
      position.pixels,
      rest,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
