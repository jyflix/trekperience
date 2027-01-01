import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/domain.dart';
import 'dak_runner.dart';
import 'role_words.dart';

/// Everyone in the app as five milestones along one road. Tapping them chooses
/// who a message is for: theirs are painted, the others stay bare.
///
/// As [run] goes from 0 to 1 a dak runner comes past and leaves a letter at
/// every painted stone.
class DakRoad extends StatelessWidget {
  const DakRoad({
    required this.audience,
    required this.counts,
    required this.run,
    required this.onRole,
    super.key,
  });

  /// Empty for everyone.
  final Set<Role> audience;
  final Map<Role, int> counts;
  final Animation<double> run;
  final ValueChanged<Role> onRole;

  static const _sky = 34.0, _shoulder = 16.0;

  bool _gets(Role role) => audience.isEmpty || audience.contains(role);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slot = box.maxWidth / Role.values.length;
      final width = math.min(50.0, slot - 12), height = width * 1.3;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: _sky + height - 6,
            height: _shoulder + 12,
            child: CustomPaint(painter: _RoadPainter(context.palette)),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, role) in Role.values.indexed)
                Expanded(
                  child: Pressable(
                    onTap: () => onRole(role),
                    selected: _gets(role),
                    label: '${role.plural}, ${counts[role] ?? 0}',
                    child: Padding(
                      padding: const EdgeInsets.only(top: _sky),
                      child: Column(
                        children: [
                          AnimatedBuilder(
                            animation: run,
                            builder: (_, stone) => Transform.translate(
                              offset: Offset(0, -7 * _Post.hop(run.value, i, _gets(role))),
                              child: stone,
                            ),
                            child: RoadStone(
                              cap: role.cap,
                              width: width,
                              height: height,
                              unpainted: !_gets(role),
                              planted: false,
                              seed: 3 + i,
                              child: Text(
                                '${counts[role] ?? 0}',
                                style: Type.figure(20).copyWith(
                                  color: _gets(role) ? StonePaint.ink : context.palette.inkSoft,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: _shoulder + 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            // Five names have to share the width of the page.
                            child: MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.25,
                              child: SnugText(
                                role == Role.leader ? 'Leaders' : role.plural,
                                align: TextAlign.center,
                                style: _gets(role)
                                    ? Type.caption.ink(context)
                                    : Type.caption.soft(context),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Post(
                    run: run,
                    gets: [for (final role in Role.values) _gets(role)],
                    foot: _sky + height,
                    face: height * .3,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// The strip of road the stones stand beside.
class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.palette);

  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    // It goes on past the margins of the page.
    final road = Rect.fromLTRB(-24, 8, size.width + 24, size.height - 2);
    canvas.drawRect(road, Paint()..color = palette.sunken);
    final dash = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = palette.inkFaint.withValues(alpha: .55);
    for (var x = road.left + 4; x < road.right; x += 26) {
      canvas.drawLine(Offset(x, road.center.dy + 2), Offset(x + 11, road.center.dy + 2), dash);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.palette != palette;
}

/// The runner, and the letters.
class _Post extends CustomPainter {
  _Post({required this.run, required this.gets, required this.foot, required this.face})
    : super(repaint: run);

  final Animation<double> run;
  final List<bool> gets;

  /// Where the stones meet the road, and how far above it a letter comes to
  /// rest.
  final double foot;
  final double face;

  static const _size = 62.0, _flight = .15;

  /// When the runner passes the stone at [i].
  static double _passes(int i) => lerp(.13, .78, i / (Role.values.length - 1));

  static double _flown(double t, int i) => clamp01((t - _passes(i)) / _flight);

  /// How high a stone jumps when its letter arrives, 0-1.
  static double hop(double t, int i, bool gets) {
    if (!gets || t == 0) return 0;
    final since = (t - _passes(i) - _flight) / .09;
    return since <= 0 || since >= 1 ? 0 : math.sin(since * math.pi);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = run.value;
    if (t == 0) return;
    final slot = size.width / gets.length;
    // The same speed all along: one slot for every step between two passes.
    final pace = slot * (gets.length - 1) / (.78 - .13);
    final x = slot / 2 + (t - .13) * pace;

    for (final (i, due) in gets.indexed) {
      final flown = _flown(t, i);
      if (!due || flown == 0) continue;
      final cx = slot * (i + .5);
      final from = Offset(cx - 16, foot - 36), to = Offset(cx + 2, foot - face);
      final up = math.sin(flown * math.pi) * 34;
      canvas
        ..save()
        ..translate(
          lerp(from.dx, to.dx, flown),
          lerp(from.dy, to.dy, flown * flown) - up - 7 * hop(t, i, due),
        )
        ..rotate(lerp(-2 * math.pi, i.isEven ? -.14 : .1, flown));
      paintLetter(canvas, width: lerp(13, 25, clamp01(flown * 2)));
      canvas.restore();
    }

    if (t < 1) {
      canvas
        ..save()
        ..translate(x, foot + DakRoad._shoulder - 2);
      paintDakRunner(canvas, turns: x / 62, size: _size);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Post old) =>
      old.run != run || old.foot != foot || old.gets.toString() != gets.toString();
}

/// How long the runner needs.
const dakRun = Duration(milliseconds: 2900);

/// For somebody who asked for less movement the letters are simply there.
const dakRunStill = Motion.settle;
