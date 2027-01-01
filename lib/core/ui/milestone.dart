import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/role.dart';
import '../motion/motion.dart';
import '../scenery/noise.dart' show clamp01;
import '../scenery/plates.dart';
import '../theme/palette.dart';
import '../theme/space.dart';
import '../theme/type.dart';
import '../util/format.dart';

/// The paints of a real milestone. An object keeps its colours in the dark, so
/// these do not change with the theme; unpainted stone does.
abstract final class StonePaint {
  static const white = Color(0xFFFBFAF5);
  static const ink = Color(0xFF14202A);
  static const inkSoft = Color(0xFF50606B);
}

/// A roadside milestone with a painted cap.
///
/// Used for who you are (the cap is your role) and for what you have reached.
/// When [cap] changes, the new colour is brushed over the old one.
class RoadStone extends StatefulWidget {
  const RoadStone({
    required this.cap,
    this.width = 120,
    this.height,
    this.capShare = .36,
    this.onCap,
    this.child,
    this.unpainted = false,
    this.planted = true,
    this.seed = 3,
    super.key,
  });

  final Color cap;
  final double width;

  /// Defaults to the proportion of a highway stone.
  final double? height;

  /// How much of the height the cap covers.
  final double capShare;

  /// Sits on the coloured cap.
  final Widget? onCap;

  /// Sits on the white face. Use [StonePaint.ink] for text.
  final Widget? child;

  /// Bare stone: something not reached yet.
  final bool unpainted;

  /// Draws the patch of grass it stands in.
  final bool planted;
  final int seed;

  @override
  State<RoadStone> createState() => _RoadStoneState();
}

class _RoadStoneState extends State<RoadStone> with SingleTickerProviderStateMixin {
  late final _brush = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
    value: 1,
  );
  late Color _old = widget.cap;
  late bool _wasBare = widget.unpainted;
  final _plates = Plates.onPhones();

  @override
  void didUpdateWidget(RoadStone was) {
    super.didUpdateWidget(was);
    if (was.cap != widget.cap || was.unpainted != widget.unpainted) {
      _old = was.cap;
      _wasBare = was.unpainted;
      Motion.reduced(context) ? _brush.value = 1 : _brush.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _brush.dispose();
    _plates?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width, h = widget.height ?? widget.width * 1.3;
    final grass = widget.planted ? w * .09 : 0.0;
    return SizedBox(
      width: w,
      height: h + grass,
      child: CustomPaint(
        painter: _StonePainter(
          old: _old,
          cap: widget.cap,
          brush: _brush,
          capShare: widget.capShare,
          bare: widget.unpainted,
          wasBare: _wasBare,
          planted: widget.planted,
          seed: widget.seed,
          night: context.palette.night,
          grass: grass,
          plates: _plates,
          pixelRatio: MediaQuery.devicePixelRatioOf(context),
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: grass),
          child: Column(
            children: [
              SizedBox(
                height: h * widget.capShare,
                child: widget.onCap == null
                    ? null
                    : Padding(
                        padding: EdgeInsets.fromLTRB(w * .2, h * .07, w * .2, h * .02),
                        child: Center(child: FittedBox(child: widget.onCap)),
                      ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: w * .1, vertical: h * .03),
                  child: widget.child == null
                      ? null
                      : Center(
                          child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StonePainter extends CustomPainter {
  _StonePainter({
    required this.old,
    required this.cap,
    required this.brush,
    required this.capShare,
    required this.bare,
    required this.wasBare,
    required this.planted,
    required this.seed,
    required this.night,
    required this.grass,
    required this.plates,
    required this.pixelRatio,
  }) : super(repaint: Listenable.merge([brush, plates]));

  final Color old, cap;
  final Animation<double> brush;
  final double capShare, grass;
  final bool bare, wasBare, planted, night;
  final int seed;
  final Plates? plates;
  final double pixelRatio;

  Color get _rock => night ? const Color(0xFF31434F) : const Color(0xFFC9D2D5);

  @override
  void paint(Canvas canvas, Size size) {
    final look = (size, grass, cap, capShare, bare, planted, night, seed);
    final isDry = (plates?.turnTo(look, pixelRatio) ?? false) && brush.value == 1;
    final w = size.width;
    (isDry ? plates : null).keep(
      canvas,
      'stone',
      Rect.fromLTRB(-w * .2, -w * .05, w * 1.2, size.height + w * .15),
      (canvas) => _stone(canvas, size),
    );
  }

  void _stone(Canvas canvas, Size size) {
    final w = size.width, h = size.height - grass;
    final face = Rect.fromLTWH(0, 0, w, h);
    final shape = StoneBorder(foot: w * .05).getOuterPath(face);
    final t = Curves.easeInOutCubic.transform(brush.value);

    if (planted) {
      canvas.drawOval(
        Rect.fromLTWH(-w * .10, h - w * .05, w * 1.24, w * .13),
        Paint()..color = const Color(0xFF071219).withValues(alpha: night ? .38 : .13),
      );
    }
    // The side of the slab, seen a little from the left.
    final body = Color.lerp(
      wasBare ? _rock : StonePaint.white,
      bare ? _rock : StonePaint.white,
      t,
    )!;
    canvas.drawPath(
      shape.shift(Offset(w * .038, -w * .006)),
      Paint()..color = Color.lerp(body, const Color(0xFF1E2C36), .46)!,
    );
    canvas
      ..save()
      ..clipPath(shape)
      ..drawRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-.9, -1),
            end: const Alignment(.8, 1),
            colors: [body, Color.lerp(body, const Color(0xFF8A8F86), .20)!],
          ).createShader(face),
      );

    if (wasBare || bare) {
      if (!wasBare) _paintCap(canvas, size, old, 1 - t, false);
      if (!bare) _paintCap(canvas, size, cap, t, true);
    } else {
      _paintCap(canvas, size, old, 1, false);
      if (t > 0) _paintCap(canvas, size, cap, t, true);
    }

    _wear(canvas, w, h);
    canvas.restore();
    if (planted) _tufts(canvas, w, h);
  }

  /// The cap is laid on in five horizontal strokes, each starting a little
  /// after the last and from the other side.
  void _paintCap(Canvas canvas, Size size, Color color, double t, bool strokes) {
    if (t <= 0) return;
    final w = size.width, h = size.height - grass;
    final bottom = h * capShare;
    final edge = Path()
      ..moveTo(-2, -2)
      ..lineTo(w + 2, -2)
      ..lineTo(w + 2, bottom);
    for (var i = 24; i >= 0; i--) {
      final u = i / 24;
      final wobble = math.sin(u * 8 + seed) * .6 + math.sin(u * 21 + seed * 2) * .4;
      edge.lineTo(u * w, bottom + wobble * h * .010);
    }
    edge.close();

    canvas.save();
    if (strokes && t < 1) {
      const n = 5;
      final wet = Path();
      for (var i = 0; i < n; i++) {
        final own = clamp01(t * 1.5 - i / n * .5);
        if (own <= 0) continue;
        final y = bottom * 1.06 * i / n - 2;
        final reach = Curves.easeInOut.transform(own) * (w * 1.3);
        final tall = bottom * 1.06 / n + 5;
        wet.addRRect(
          RRect.fromRectAndRadius(
            i.isEven
                ? Rect.fromLTWH(-w * .12, y, reach, tall)
                : Rect.fromLTWH(w * 1.12 - reach, y, reach, tall),
            Radius.circular(tall * .5),
          ),
        );
      }
      canvas.clipPath(wet);
    }
    final area = Rect.fromLTWH(0, 0, w, bottom);
    canvas.drawPath(
      edge,
      Paint()
        ..color = color.withValues(alpha: strokes ? 1 : t)
        ..shader = LinearGradient(
          begin: const Alignment(-1, -.8),
          end: const Alignment(1, .8),
          colors: [
            Color.lerp(color, Colors.white, .16)!.withValues(alpha: strokes ? 1 : t),
            color.withValues(alpha: strokes ? 1 : t),
            Color.lerp(color, Colors.black, .12)!.withValues(alpha: strokes ? 1 : t),
          ],
          stops: const [0, .45, 1],
        ).createShader(area),
    );
    canvas.restore();
  }

  /// Chips and dust. Just enough to stop it looking like plastic.
  void _wear(Canvas canvas, double w, double h) {
    final r = math.Random(seed * 31 + 7);
    final chip = Paint()..color = const Color(0xFF55616A).withValues(alpha: .17);
    for (var i = 0; i < 11; i++) {
      final c = Offset(r.nextDouble() * w, h * (.18 + r.nextDouble() * .8));
      final s = w * (.006 + r.nextDouble() * .013);
      canvas.drawOval(Rect.fromCenter(center: c, width: s * 2.6, height: s * 1.5), chip);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, h * .86, w, h * .14),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0x00796B53), const Color(0xFF796B53).withValues(alpha: .22)],
        ).createShader(Rect.fromLTWH(0, h * .86, w, h * .14)),
    );
  }

  void _tufts(Canvas canvas, double w, double h) {
    final r = math.Random(seed * 17 + 1);
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 26; i++) {
      final side = i.isEven ? -1 : 1;
      final u = math.pow(r.nextDouble(), 1.5).toDouble();
      final x = w * .5 + side * (w * .56 - u * w * .30);
      final tall = w * (.05 + r.nextDouble() * .10);
      blade
        ..strokeWidth = math.max(1, w * .012)
        ..color = Color.lerp(const Color(0xFF5E7F42), const Color(0xFFA9B45E), r.nextDouble())!;
      final lean = (r.nextDouble() - .5) * tall * .9;
      canvas.drawPath(
        Path()
          ..moveTo(x, h + w * .03)
          ..quadraticBezierTo(x + lean * .2, h - tall * .5, x + lean, h + w * .03 - tall),
        blade,
      );
    }
  }

  @override
  bool shouldRepaint(_StonePainter o) =>
      o.old != old ||
      o.cap != cap ||
      o.bare != bare ||
      o.night != night ||
      o.capShare != capShare ||
      o.wasBare != wasBare ||
      o.pixelRatio != pixelRatio;
}

/// A person. The band across the top is the cap of their milestone, so a role
/// can be read at a glance without a label.
class Avatar extends StatelessWidget {
  const Avatar({required this.initials, required this.role, this.size = 44, this.name, super.key});

  final String initials;
  final Role role;
  final double size;

  /// Read out by screen readers. Leave null when the name is right beside it.
  final String? name;

  @override
  Widget build(BuildContext context) => Semantics(
    image: name != null,
    label: name == null ? null : '$name, ${role.label}',
    excludeSemantics: true,
    child: TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: role.cap),
      duration: Motion.settle,
      builder: (context, cap, child) =>
          CustomPaint(painter: _AvatarPainter(cap ?? role.cap, context.palette), child: child),
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.only(top: size * .23),
          child: Center(
            child: Text(
              initials,
              textScaler: TextScaler.noScaling,
              style: Type.figure(
                size * .38,
                weight: 660,
                width: 92,
              ).copyWith(color: context.palette.ink),
            ),
          ),
        ),
      ),
    ),
  );
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(this.cap, this.c);

  final Color cap;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    // An admin's black cap would vanish into the dark theme, so there it goes
    // all the way to black on a lighter face.
    final paint = c.night && cap.computeLuminance() < .04 ? const Color(0xFF04070A) : cap;
    canvas
      ..save()
      ..clipPath(Path()..addOval(r))
      ..drawRect(r, Paint()..color = c.night ? const Color(0xFF2B3F4D) : const Color(0xFFDCE4E9))
      ..drawRect(Rect.fromLTWH(0, 0, size.width, size.height * .27), Paint()..color = paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_AvatarPainter old) => old.cap != cap || old.c != c;
}

/// Several people, overlapping, with a count for the rest.
class AvatarStack extends StatelessWidget {
  const AvatarStack({required this.people, this.size = 34, this.max = 4, super.key});

  final List<({String initials, Role role})> people;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final shown = people.take(max).toList();
    final rest = people.length - shown.length;
    final step = size * .76;
    final slots = shown.length + (rest > 0 ? 1 : 0);
    Widget ring(Widget child) => DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.surface, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
      ),
      child: child,
    );
    return Semantics(
      label: Format.plural(people.length, 'person', 'people'),
      excludeSemantics: true,
      child: SizedBox(
        width: slots == 0 ? 0 : size + step * (slots - 1),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (i, p) in shown.indexed)
              Positioned(
                left: i * step,
                child: ring(Avatar(initials: p.initials, role: p.role, size: size)),
              ),
            if (rest > 0)
              Positioned(
                left: shown.length * step,
                child: ring(
                  Container(
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                    child: Text(
                      '+$rest',
                      textScaler: TextScaler.noScaling,
                      style: Type.figure(size * .36).copyWith(color: c.surface),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Difficulty as the hill ahead: one small peak to four.
class Peaks extends StatelessWidget {
  const Peaks({
    required this.level,
    this.of = 4,
    this.height = 15,
    this.label,
    this.color,
    super.key,
  });

  /// From 1 to [of].
  final int level;
  final int of;
  final double height;

  /// Read out, for example "Moderate".
  final String? label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CustomPaint(
      size: Size(height * (.62 * of + .42), height),
      painter: _PeaksPainter(level, of, color ?? context.palette.ink, context.palette.line),
    ),
  );
}

class _PeaksPainter extends CustomPainter {
  _PeaksPainter(this.level, this.of, this.on, this.off);

  final int level, of;
  final Color on, off;

  /// Lists are full of them, and there are only a few sizes.
  static final _cut = <(int, double), List<Path>>{};

  /// What is to be seen of each peak, the lowest first. It ends a little short
  /// of those before it, so they stay separate shapes on any background.
  static List<Path> _peaks(int of, double height) => _cut[(of, height)] ??= () {
    final seen = <Path>[];
    final before = Path();
    for (var i = 0; i < of; i++) {
      final h = height * (.46 + .54 * (i + 1) / of);
      final x = i * height * .62;
      final w = height * 1.04;
      final peak = Path()
        ..moveTo(x, height)
        ..lineTo(x + w * .42, height - h)
        ..lineTo(x + w * .56, height - h * .72)
        ..lineTo(x + w * .64, height - h * .76)
        ..lineTo(x + w, height)
        ..close();
      seen.add(Path.combine(PathOperation.difference, peak, before));
      for (var a = 0; a < 12; a++) {
        before.addPath(peak, Offset.fromDirection(a * math.pi / 6, height * .08));
      }
    }
    return seen;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final lit = Path(), dim = Path();
    for (final (i, peak) in _peaks(of, size.height).indexed) {
      (i < level ? lit : dim).addPath(peak, Offset.zero);
    }
    canvas
      ..drawPath(dim, Paint()..color = off)
      ..drawPath(lit, Paint()..color = on);
  }

  @override
  bool shouldRepaint(_PeaksPainter old) =>
      old.level != level || old.of != of || old.on != on || old.off != off;
}

/// The twelve months, with the good ones lit and the closed ones struck out.
class SeasonStrip extends StatelessWidget {
  const SeasonStrip({
    required this.best,
    this.avoid = const [],
    this.now,
    this.height = 30,
    this.letters = true,
    this.t = 1,
    super.key,
  });

  final List<int> best;
  final List<int> avoid;

  /// The current month, marked with a small sun.
  final int? now;
  final double height;
  final bool letters;

  /// Draw-in progress, for use inside a `Reveal`.
  final double t;

  static const _initials = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Row(
      children: [
        for (var m = 1; m <= 12; m++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: m == 12 ? 0 : 3),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    size: Size(double.infinity, height),
                    painter: _MonthPainter(
                      good: best.contains(m),
                      shut: avoid.contains(m),
                      t: clamp01(t * 2 - m / 12),
                      c: c,
                    ),
                  ),
                  if (letters) ...[
                    const SizedBox(height: 5),
                    Text(
                      _initials[m - 1],
                      textScaler: TextScaler.noScaling,
                      style: Type.caption
                          .vary(weight: m == now ? 800 : 500)
                          .copyWith(color: m == now ? c.ink : c.inkSoft),
                    ),
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: m == now ? c.sunInk : Colors.transparent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _MonthPainter extends CustomPainter {
  _MonthPainter({required this.good, required this.shut, required this.t, required this.c});

  final bool good, shut;
  final double t;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5));
    canvas.drawRRect(r, Paint()..color = c.sunken);
    if (good && t > 0) {
      final h = size.height * Motion.ascend.transform(t);
      canvas
        ..save()
        ..clipRRect(r)
        ..drawRect(Rect.fromLTWH(0, size.height - h, size.width, h), Paint()..color = c.sun)
        ..restore();
    } else if (shut) {
      canvas
        ..save()
        ..clipRRect(r);
      final hatch = Paint()
        ..color = c.inkFaint.withValues(alpha: .55 * t)
        ..strokeWidth = 1.4;
      for (var x = -size.height; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), hatch);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) =>
      old.t != t || old.good != good || old.shut != shut || old.c != c;
}
