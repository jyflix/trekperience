import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import 'skyline.dart';
import 'skyline_painter.dart';

/// Everything they have walked, as one line of hills. A walker crosses it from
/// the first trek to the latest while the totals add up; after that a finger
/// takes them back and forth.
class JournalSkyline extends ConsumerStatefulWidget {
  const JournalSkyline({required this.walks, super.key});

  final List<Walk> walks;

  @override
  ConsumerState<JournalSkyline> createState() => _JournalSkylineState();
}

class _JournalSkylineState extends ConsumerState<JournalSkyline> {
  final _scroll = ScrollController();
  final _at = ValueNotifier<({double x, bool isLeaving})>((x: 0, isLeaving: false));
  SkylineLand? _land;
  Object? _builtFor;
  var _labels = <TextPainter>[];

  /// On the way to the last camp by themselves. A finger that only scrolls the
  /// page would stop the walker there, and the totals with them.
  bool _walks = false;

  /// The finger that slides the hills while the walker is still on the way.
  Drag? _slide;

  static const _height = 236.0;

  Skyline get _skyline => _land!.skyline;

  /// The walker comes to rest at the last camp, and can go on as far as the
  /// foot of the next hill.
  double get _first => _skyline.hills.first.left;
  double get _last => _skyline.hills.last.right;
  double get _end => _skyline.ahead?.from ?? _last;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _walkUp());
  }

  @override
  void didUpdateWidget(JournalSkyline old) {
    super.didUpdateWidget(old);
    // A new trek is worth walking to.
    if (old.walks.length != widget.walks.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _walkUp());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _at.dispose();
    _clearLabels();
    super.dispose();
  }

  void _clearLabels() {
    for (final label in _labels) {
      label.dispose();
    }
  }

  void _follow() {
    final direction = _scroll.position.userScrollDirection;
    _at.value = (
      x: _first + _scroll.offset,
      isLeaving: direction == ScrollDirection.idle
          ? _at.value.isLeaving
          : direction == ScrollDirection.forward,
    );
  }

  Future<void> _walkUp() async {
    if (!mounted || !_scroll.hasClients) return;
    final end = _last - _first;
    _at.value = (x: _at.value.x, isLeaving: false);
    if (Motion.reduced(context)) return _scroll.jumpTo(end);
    final ahead = (end - _scroll.offset).abs();
    if (ahead < 1) return _follow();
    setState(() => _walks = true);
    await _scroll.glideTo(
      end,
      duration: Duration(milliseconds: (900 + ahead * 1.3).clamp(900, 2800).round()),
      curve: Curves.easeInOutCubic,
    );
    if (mounted) setState(() => _walks = false);
  }

  void _build({required bool feet}) {
    final next = ref.watch(nextTripProvider);
    final today = ref.watch(todayProvider);
    final scaler = MediaQuery.textScalerOf(context);
    final key = (widget.walks, next?.booking.id, feet, scaler, context.palette);
    if (key == _builtFor) return;
    _builtFor = key;
    final skyline = Skyline.of(
      widget.walks,
      planned: next == null ? null : (trek: next.trek, start: next.batch.start),
    );
    _land = SkylineLand(skyline, height: _height);
    _clearLabels();
    TextPainter label(String name, String when, Color color) => TextPainter(
      text: TextSpan(
        text: '$name\n',
        style: Type.smallStrong.copyWith(color: color, height: 1.35),
        children: [
          TextSpan(
            text: when,
            style: Type.caption.copyWith(color: context.palette.inkSoft),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    _labels = [
      for (final hill in skyline.hills)
        label(
          hill.trek?.name ?? 'A trek',
          '${Format.monthShort(hill.log.startedAt.month)} ${hill.log.startedAt.year}',
          context.palette.ink,
        ),
      if (skyline.ahead case final ahead?)
        label(ahead.trek!.name, switch (next!.daysToGo(today)) {
          <= 0 => 'now',
          final days => 'in ${Format.days(days)}',
        }, context.palette.inkSoft),
    ];
  }

  void _tap(TapUpDetails tap, double width) {
    final x = _at.value.x + tap.localPosition.dx - width * SkylinePainter.anchor;
    for (final hill in _skyline.hills) {
      if (x >= hill.left && x <= hill.right) {
        Haptics.tap();
        context.push(Routes.journalEntry(hill.log.id));
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final feet = ref.feet;
    _build(feet: feet);
    final c = context.palette;
    final foot = _labels.first.height + 18;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: Space.pageOf(context),
          child: ValueListenableBuilder(
            valueListenable: _at,
            builder: (_, at, _) => _Totals(at: _skyline.at(at.x), feet: feet),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) => Semantics(
            label:
                'Your treks as a line of hills, '
                '${[for (final hill in _skyline.hills) hill.trek?.name].nonNulls.join(', ')}',
            child: SizedBox(
              height: _height + foot,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: SkylinePainter(
                          land: _land!,
                          at: _at,
                          feet: feet,
                          labels: _labels,
                          foot: foot,
                          colors: (
                            ink: c.ink,
                            soft: c.inkSoft,
                            line: c.line,
                            far: Color.lerp(c.ground, c.sunken, .85)!,
                            ground: c.ground,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (tap) => _tap(tap, box.maxWidth),
                      // One that slides them has them at once. At rest the scroll
                      // view below is quicker, and these are never asked.
                      onHorizontalDragStart: (start) =>
                          _slide = _scroll.position.drag(start, () => _slide = null),
                      onHorizontalDragUpdate: (by) => _slide?.update(by),
                      onHorizontalDragEnd: (end) => _slide?.end(end),
                      onHorizontalDragCancel: () => _slide?.cancel(),
                      child: IgnorePointer(
                        ignoring: _walks,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(width: _end - _first + box.maxWidth, height: 1),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What lies behind the walker, at this step.
class _Totals extends StatelessWidget {
  const _Totals({required this.at, required this.feet});

  final SkylineMoment at;
  final bool feet;

  @override
  Widget build(BuildContext context) {
    Widget figure(String value, String unit, String label, double size) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: value,
              children: [
                if (unit.isNotEmpty)
                  TextSpan(text: ' $unit', style: Type.figure(size * .5, weight: 560)),
              ],
            ),
            style: Type.figure(size, weight: 680).ink(context),
          ),
          Text(label, style: Type.small.soft(context)),
        ],
      ),
    );
    return Wrap(
      spacing: 26,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        figure(
          Format.count(Format.altitudeValue(at.ascentM.round(), feet: feet)),
          feet ? 'ft' : 'm',
          'climbed',
          50,
        ),
        figure(Format.count(at.km.round()), 'km', 'on foot', 32),
        figure(Format.count(at.treks), '', at.treks == 1 ? 'trek done' : 'treks done', 32),
      ],
    );
  }
}
