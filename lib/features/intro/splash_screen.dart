import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/role_scene.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/trail_mark.dart';
import '../../data/store/clock.dart';
import '../../data/store/session.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'climb_view.dart';

/// Picks up where the native launch screen stops: the same stone on the same
/// ground. Then its painted sky clears, and the stone is a window you walk
/// through into the place that comes next.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  /// The size the native launch screens draw the mark at.
  static const markHeight = 100.0;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isCompleted) _leave();
    });

  /// Whose view it is. Read once: nothing may change under someone's feet.
  late final Role? _role = ref.read(sessionProvider).isSignedIn ? ref.read(roleProvider) : null;
  late final double _hour = () {
    if (_role == null) return ClimbView.hourAt(0);
    final now = ref.read(clockProvider)();
    return now.hour + now.minute / 60;
  }();
  bool _left = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_run.isAnimating || _run.isCompleted) return;
    _run
      ..duration = Duration(milliseconds: Motion.reduced(context) ? 800 : 1700)
      ..forward();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    // A shortcut or a reminder may have led them on already. This page is still
    // there while it fades, and must not send them home from SOS.
    if (GoRouter.of(context).state.uri.path != Routes.splash) return;
    final session = ref.read(sessionProvider);
    context.go(
      session.isSignedIn
          ? Routes.home
          : session.sawWelcome
          ? Routes.signIn
          : Routes.welcome,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final role = _role;
    final light = Light.at(_hour, role?.scene.air ?? ClimbView.air);
    final view = role == null
        ? const ClimbView(climb: AlwaysStoppedAnimation(0))
        : Diorama(scene: role.scene, hour: _hour);
    final still = Motion.reduced(context);
    return AnnotatedRegion(
      value: TrailTheme.bars(c),
      child: Scaffold(
        backgroundColor: c.ground,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _leave,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (still)
                FadeTransition(
                  opacity: _run.drive(CurveTween(curve: const Interval(.25, .7))),
                  child: view,
                )
              else
                ClipPath(
                  clipper: _Window(_run),
                  child: _StepBack(run: _run, child: view),
                ),
              if (still)
                FadeTransition(
                  opacity: _run.drive(
                    Tween<double>(
                      begin: 1,
                      end: 0,
                    ).chain(CurveTween(curve: const Interval(.25, .6))),
                  ),
                  child: const Center(child: TrailMark(height: SplashScreen.markHeight)),
                )
              else
                Semantics(
                  label: 'Trekperience',
                  image: true,
                  child: CustomPaint(painter: _MarkPainter(_run)),
                ),
              Align(
                alignment: const Alignment(0, -.72),
                child: _Name(
                  run: _run,
                  color: light.wantsWhiteText ? Colors.white : Palette.day.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How large the stone stands at [t], 1 as on the launch screen. It grows the
/// way a doorway does when you walk up to it: slowly, then all at once.
double _grown(double t, Size size) {
  // Large enough that the arch clears both upper corners.
  final full = math.max(size.width / 44, size.height / 62) * 1.05;
  final near = const Cubic(.6, 0, .55, 1).transform(clamp01((t - .09) / .53));
  return math.exp(math.log(full) * near);
}

/// Places the mark's 74 x 100 box in the middle of the screen, [scale] times
/// as large.
Matrix4 _standing(Size size, double scale) {
  const box = TrailMarkPainter.box;
  return Matrix4.identity()
    ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1)
    ..translateByDouble(-box.width / 2, -box.height / 2, 0, 1);
}

class _Window extends CustomClipper<Path> {
  const _Window(this.run) : super(reclip: run);

  final Animation<double> run;
  static final _stone = TrailMarkPainter.stone();

  @override
  Path getClip(Size size) {
    if (run.value == 0) return Path();
    return _stone.transform(_standing(size, _grown(run.value, size) * .99).storage);
  }

  @override
  bool shouldReclip(_Window old) => old.run != run;
}

/// The view settles as you come through the window.
class _StepBack extends StatelessWidget {
  const _StepBack({required this.run, required this.child});

  final Animation<double> run;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: run,
    builder: (_, child) => Transform.scale(
      scale: 1 + .22 * (1 - Motion.ascend.transform(clamp01((run.value - .09) / .7))),
      alignment: const Alignment(0, .2),
      child: child,
    ),
    child: child,
  );
}

/// The painted stone. Its sky clears first, then the painted peak sinks and the
/// real ones are left.
class _MarkPainter extends CustomPainter {
  _MarkPainter(this.run) : super(repaint: run);

  final Animation<double> run;

  static final _stone = TrailMarkPainter.stone();
  static final _peak = Path.combine(
    PathOperation.intersect,
    TrailMarkPainter.snows(),
    TrailMarkPainter.stone(),
  );
  static final _sky = Path.combine(
    PathOperation.difference,
    TrailMarkPainter.stone(),
    TrailMarkPainter.snows(),
  );
  static final _trail = TrailMarkPainter.walked(1);

  @override
  void paint(Canvas canvas, Size size) {
    final t = run.value;
    final cleared = smoothstep(.06, .27, t), gone = smoothstep(.20, .47, t);
    if (gone == 1) return;
    canvas
      ..save()
      ..transform(_standing(size, _grown(t, size)).storage);
    const mark = TrailMarkPainter();
    if (cleared == 0) {
      mark.paint(canvas, TrailMarkPainter.box);
      canvas.restore();
      return;
    }
    // The paint runs off the way it runs on in [TrailMark], from the top down.
    final line = cleared * 76;
    canvas
      ..clipPath(_stone)
      ..save()
      ..clipRect(Rect.fromLTRB(0, line, 74, 100))
      ..drawPath(_sky, Paint()..color = mark.sky)
      ..restore()
      ..translate(0, 72 * gone * gone)
      ..drawPath(_peak, Paint()..color = mark.snow)
      ..drawPath(_trail, Paint()..color = mark.trail)
      ..restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.run != run;
}

/// The name, set letter by letter along the font's width axis, as if the type
/// took a deep breath.
class _Name extends StatelessWidget {
  const _Name({required this.run, required this.color});

  final Animation<double> run;
  final Color color;

  static const _name = 'Trekperience';

  @override
  Widget build(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).width * .118).clamp(34.0, 60.0);
    final still = Motion.reduced(context);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: run,
        builder: (_, _) => Text.rich(
          TextSpan(
            children: [
              for (var i = 0; i < _name.length; i++)
                () {
                  final start = still ? .3 : .40 + .018 * i;
                  final t = clamp01((run.value - start) / .34);
                  final open = still ? 1.0 : Motion.ascend.transform(t);
                  return TextSpan(
                    text: _name[i],
                    style: Type.hero
                        .vary(width: lerp(75, 118, open), weight: lerp(300, 740, open))
                        .copyWith(
                          fontSize: size,
                          height: 1,
                          color: color.withValues(alpha: clamp01(t * 2.4)),
                        ),
                  );
                }(),
            ],
          ),
          textScaler: TextScaler.noScaling,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
        ),
      ),
    );
  }
}
