import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/word_cache.dart';
import '../../core/util/format.dart';
import 'climb_painter.dart';
import 'climb_shape.dart';
import 'walk_reader.dart';

/// The whole climb, pinned under the bar while its days scroll by. Dragging
/// along it or tapping it takes the page to that part of the walk.
class ClimbStrip extends ConsumerStatefulWidget {
  const ClimbStrip({required this.reader, required this.scene, super.key});

  final WalkReader reader;
  final SceneSpec scene;

  @override
  ConsumerState<ClimbStrip> createState() => _ClimbStripState();
}

class _ClimbStripState extends ConsumerState<ClimbStrip> {
  final _words = WordCache();
  ClimbShape? _shape;
  bool _dragging = false;
  int _day = 0;

  WalkReader get _reader => widget.reader;

  /// Room for the height being read, above the hill.
  static const _head = 56.0, _foot = 46.0, _readoutWidth = 160.0, _shortReadoutWidth = 92.0;

  ClimbShape _shapeFor(Size size) {
    final now = _shape;
    if (now != null && now.size == size && now.plan == _reader.plan) return now;
    return _shape = ClimbShape(
      _reader.plan,
      size,
      head: _head,
      foot: _foot,
      seed: widget.scene.seed,
    );
  }

  @override
  void initState() {
    super.initState();
    _reader.spot.addListener(_onSpot);
  }

  @override
  void didUpdateWidget(ClimbStrip old) {
    super.didUpdateWidget(old);
    if (old.reader == _reader) return;
    old.reader.spot.removeListener(_onSpot);
    _reader.spot.addListener(_onSpot);
  }

  void _onSpot() {
    final day = _reader.spot.value.day;
    if (day == _day) return;
    _day = day;
    if (_dragging) Haptics.tick();
  }

  @override
  void dispose() {
    _reader.spot.removeListener(_onSpot);
    _words.dispose();
    super.dispose();
  }

  void _toDay(int by) => _reader.goToDay(_reader.spot.value.day + by, still: true);

  String _say(WalkSpot spot) {
    final plan = _reader.plan;
    return 'Day ${plan.days[spot.day].plan.day}, ${Format.km(spot.km)} of ${Format.km(plan.km)}, '
        'at ${ref.altitude(plan.altitudeAt(spot.km))}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final plan = _reader.plan;
    final top = plan.top;
    final topLabel = top == null ? '' : '${top.name}, ${ref.altitude(top.altitudeM)}';
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: LayoutBuilder(
        builder: (context, box) {
          final shape = _shapeFor(box.biggest);
          // On a narrow phone the height alone, or it runs into the summit.
          final isNarrow = box.maxWidth < 350;
          final width = MediaQuery.textScalerOf(context)
              .scale(isNarrow ? _shortReadoutWidth : _readoutWidth);
          final side = shape.clearestSide(width);
          return ValueListenableBuilder(
            valueListenable: _reader.spot,
            builder: (context, spot, painted) {
              final next = spot.day + 1 < plan.days.length ? plan.days[spot.day + 1] : null;
              final before = spot.day > 0 ? plan.days[spot.day - 1] : null;
              return Semantics(
                container: true,
                slider: true,
                label: 'The climb',
                value: _say(spot),
                increasedValue: next == null ? null : 'Day ${next.plan.day}',
                decreasedValue: before == null ? null : 'Day ${before.plan.day}',
                onIncrease: next == null ? null : () => _toDay(1),
                onDecrease: before == null ? null : () => _toDay(-1),
                excludeSemantics: true,
                child: painted,
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) =>
                  _reader.goToKm(shape.km(d.localPosition.dx), glide: !Motion.reduced(context)),
              onHorizontalDragStart: (d) {
                _dragging = true;
                _reader.goToKm(shape.km(d.localPosition.dx));
              },
              onHorizontalDragUpdate: (d) => _reader.goToKm(shape.km(d.localPosition.dx)),
              onHorizontalDragEnd: (_) => _dragging = false,
              onHorizontalDragCancel: () => _dragging = false,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The days come out from under the ground, not from behind a
                  // ruler.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -14,
                    height: 15,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [c.ground, c.ground.withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: Reveal(
                        curve: Motion.ascend,
                        builder: (context, t) => CustomPaint(
                          painter: ClimbPainter(
                            shape: shape,
                            spot: _reader.spot,
                            docked: _reader.sky,
                            rise: t,
                            scene: widget.scene,
                            sun: c.sun,
                            onSun: c.onSun,
                            topLabel: topLabel,
                            readout: Alignment(side, -1).inscribe(
                              Size(width, 44),
                              EdgeInsets.symmetric(
                                horizontal: Space.sideOf(context) - Space.gutter / 2,
                                vertical: Space.gutter / 2,
                              ).deflateRect(Offset.zero & box.biggest),
                            ),
                            scaler: MediaQuery.textScalerOf(context),
                            page: c.ground,
                            words: _words,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: Space.sideOf(context),
                    right: Space.sideOf(context),
                    child: Align(
                      alignment: Alignment(side, 0),
                      child: _Altimeter(reader: _reader, isShort: isNarrow),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    height: RidgeEdge.height,
                    child: RidgeEdge(color: c.ground, seed: widget.scene.seed + 4),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The height at the walker and how far along that is, as they change.
class _Altimeter extends ConsumerWidget {
  const _Altimeter({required this.reader, required this.isShort});

  final WalkReader reader;

  /// Without the distance.
  final bool isShort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    final page = context.palette.ground;
    return ListenableBuilder(
      listenable: Listenable.merge([reader.spot, reader.sky]),
      builder: (context, _) {
        final plan = reader.plan, spot = reader.spot.value;
        final ink = inkOver(Light.at(climbHour(spot.read)), page, reader.sky.value.near);
        final height = Format.altitudeValue(plan.altitudeAt(spot.km), feet: feet);
        return Text.rich(
          TextSpan(
            text: Format.count(height),
            children: [
              TextSpan(text: feet ? ' ft' : ' m', style: Type.figure(16, weight: 560)),
              if (!isShort)
                TextSpan(
                  text: '    ${spot.km.toStringAsFixed(1)} km',
                  style: Type.figure(16, weight: 560),
                ),
            ],
          ),
          style: Type.figure(28).tint(ink),
          maxLines: 1,
          softWrap: false,
        );
      },
    );
  }
}
