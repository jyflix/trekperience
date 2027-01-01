import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'mini_stone.dart';
import 'people_filter.dart';
import 'role_words.dart';

/// Everyone on the platform as a milestone, standing in rows by role.
///
/// The ones the admin is not looking for lose their paint. Tapping a row looks
/// for that role. While somebody is typing the rows close up into one crowd,
/// which leaves room for the keyboard and for the names.
class PeopleCrowd extends StatefulWidget {
  const PeopleCrowd({
    required this.people,
    required this.filter,
    required this.gathered,
    required this.onRole,
    super.key,
  });

  final List<AppUser> people;
  final PeopleFilter filter;
  final bool gathered;

  /// Gets null when the row that was picked is tapped again.
  final ValueChanged<Role?> onRole;

  @override
  State<PeopleCrowd> createState() => _PeopleCrowdState();
}

class _PeopleCrowdState extends State<PeopleCrowd> with TickerProviderStateMixin {
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _brush = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
    value: 1,
  );
  late final _gather = AnimationController(
    vsync: this,
    duration: Motion.settle,
    value: widget.gathered ? 1 : 0,
  );

  late List<AppUser> _people = _inRows();
  late List<_Coat> _coats = [
    for (final user in _people) (before: 1, after: widget.filter.matches(user) ? 1 : 0),
  ];

  List<AppUser> _inRows() => [...widget.people]
    ..sort((a, b) {
      final byRole = a.role.index.compareTo(b.role.index);
      return byRole != 0 ? byRole : a.name.compareTo(b.name);
    });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _rise.value = 1;
    } else if (_rise.value == 0) {
      _rise.forward();
    }
  }

  @override
  void didUpdateWidget(PeopleCrowd old) {
    super.didUpdateWidget(old);
    final still = Motion.reduced(context);
    if (old.filter != widget.filter || old.people != widget.people) {
      final now = {
        for (final (i, user) in _people.indexed)
          user.id: _coatAt(_coats[i], _brush.value, i, _people.length),
      };
      _people = _inRows();
      _coats = [
        for (final user in _people)
          (before: now[user.id] ?? 0, after: widget.filter.matches(user) ? 1 : 0),
      ];
      still ? _brush.value = 1 : _brush.forward(from: 0);
    }
    if (old.gathered != widget.gathered) {
      final target = widget.gathered ? 1.0 : 0.0;
      still ? _gather.value = target : _gather.animateTo(target, curve: Motion.cross);
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _brush.dispose();
    _gather.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.4,
    child: LayoutBuilder(
      builder: (context, box) {
        final plan = _Plan(
          [for (final role in Role.values) _people.where((user) => user.role == role).length],
          box.maxWidth,
          _labelWidth(context),
          MediaQuery.textScalerOf(context).scale(1),
        );
        return AnimatedBuilder(
          animation: _gather,
          builder: (context, crowd) => SizedBox(
            height: lerp(plan.height, plan.gatheredHeight, _gather.value),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: crowd!),
                if (_gather.value < 1)
                  for (final role in Role.values)
                    Positioned.fromRect(
                      rect: plan.rows[role.index],
                      child: Opacity(
                        opacity: clamp01(1 - _gather.value * 2.5),
                        child: IgnorePointer(
                          ignoring: widget.gathered,
                          child: _RowName(
                            role: role,
                            people: _people.where((user) => user.role == role).toList(),
                            filter: widget.filter,
                            above: plan.stacked,
                            onTap: () => widget.onRole(widget.filter.role == role ? null : role),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _CrowdPainter(
                people: _people,
                coats: _coats,
                plan: plan,
                rise: _rise,
                brush: _brush,
                gather: _gather,
                c: context.palette,
              ),
            ),
          ),
        );
      },
    ),
  );

  double _labelWidth(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    var width = 0.0;
    for (final role in Role.values) {
      final painter = TextPainter(
        text: TextSpan(text: role.plural, style: _RowName.style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      width = math.max(width, painter.width);
      painter.dispose();
    }
    return width + scaler.scale(_RowName.figures);
  }
}

/// How much paint a stone had before the last change, and will have after it.
typedef _Coat = ({double before, double after});

double _coatAt(_Coat coat, double t, int i, int of) {
  // A brush goes along the crowd.
  final own = clamp01(t * 1.7 - i / math.max(1, of) * .7);
  return lerp(coat.before, coat.after, Motion.cross.transform(own));
}

class _RowName extends StatelessWidget {
  const _RowName({
    required this.role,
    required this.people,
    required this.filter,
    required this.above,
    required this.onTap,
  });

  final Role role;
  final List<AppUser> people;
  final PeopleFilter filter;

  /// Over the stones instead of beside them, when letters are large.
  final bool above;
  final VoidCallback onTap;

  static final style = Type.smallStrong;

  /// Room for the number in front of the name.
  static const figures = 34.0;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final found = people.where(filter.matches).length;
    final picked = filter.role == role;
    final quiet = found == 0 && !picked;
    return Pressable(
      onTap: onTap,
      selected: picked,
      depth: .02,
      focusRadius: Corners.controlAll,
      label: filter.isEmpty || found == people.length
          ? '${role.plural}, ${Format.plural(people.length, 'person', 'people')}'
          : '${role.plural}, $found of ${people.length}',
      child: Align(
        alignment: above ? Alignment.topLeft : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(figures),
              child: Text(
                '$found',
                style: Type.figure(20, weight: 680).tint(quiet ? c.inkFaint : c.ink),
              ),
            ),
            Text(role.plural, style: style.tint(quiet ? c.inkFaint : (picked ? c.ink : c.inkSoft))),
          ],
        ),
      ),
    );
  }
}

/// Where everybody stands, in rows and gathered.
class _Plan {
  _Plan(List<int> counts, double width, double label, double scale)
    : stacked = label > width * .46 {
    final left = stacked ? 0.0 : label + 18;
    final perRow = math.max(1, ((width - left + _gap) / _pitch).floor());
    final perLine = math.max(1, ((width + _gap) / _pitch).floor());
    final over = stacked ? 22 * scale + 6 : 0.0;
    var y = 0.0, n = 0;
    for (final count in counts) {
      final lines = math.max(1, (count / perRow).ceil());
      final block = lines * _line - _rowGap;
      final tall = math.max(46.0, over + block + 16);
      rows.add(Rect.fromLTWH(0, y, width, tall));
      final top = stacked ? y + over + 4 : y + (tall - block) / 2;
      for (var i = 0; i < count; i++, n++) {
        apart.add(Offset(left + i % perRow * _pitch, top + i ~/ perRow * _line) & stone);
        together.add(Offset(n % perLine * _pitch, n ~/ perLine * _line) & stone);
      }
      y += tall;
    }
    height = y;
    gatheredHeight = math.max(1, (n / perLine).ceil()) * _line;
  }

  static const stone = Size(12.5, 17);
  static const _gap = 3.0, _rowGap = 5.0;
  static final _pitch = stone.width + _gap, _line = stone.height + _rowGap;

  final bool stacked;
  final rows = <Rect>[];
  final apart = <Rect>[];
  final together = <Rect>[];
  late final double height, gatheredHeight;
}

class _CrowdPainter extends CustomPainter {
  _CrowdPainter({
    required this.people,
    required this.coats,
    required this.plan,
    required this.rise,
    required this.brush,
    required this.gather,
    required this.c,
  }) : super(repaint: Listenable.merge([rise, brush, gather]));

  final List<AppUser> people;
  final List<_Coat> coats;
  final _Plan plan;
  final Animation<double> rise, brush, gather;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final n = people.length;
    final rule = Paint()..color = c.line.withValues(alpha: clamp01(1 - gather.value * 2));
    for (final row in plan.rows.skip(1)) {
      canvas.drawRect(Rect.fromLTWH(0, row.top, row.width, 1), rule);
    }
    for (final (i, user) in people.indexed) {
      final up = Motion.ascend.transform(clamp01(rise.value * 1.9 - i / n * .9));
      if (up == 0) continue;
      final at = Rect.lerp(plan.apart[i], plan.together[i], gather.value)!;
      canvas
        ..save()
        ..translate(at.center.dx, at.bottom)
        ..scale(1, up);
      // Somebody whose account is paused does not stand straight.
      if (user.suspended) canvas.rotate(.24);
      paintMiniStone(
        canvas,
        Rect.fromLTWH(-at.width / 2, -at.height, at.width, at.height),
        cap: user.role.cap,
        palette: c,
        paint: _coatAt(coats[i], brush.value, i, n),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CrowdPainter old) =>
      old.people != people || old.coats != coats || old.c != c || old.plan != plan;
}
