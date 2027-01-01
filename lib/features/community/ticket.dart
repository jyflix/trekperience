import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// Paper that can be torn in two: a bite out of each side, with a row of
/// holes between them.
class TicketPaper extends StatelessWidget {
  const TicketPaper({required this.stub, required this.body, super.key});

  final Widget stub;
  final Widget body;

  static const _bite = 9.0;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(color: c.surface, shape: const _Half(top: true)),
          child: stub,
        ),
        CustomPaint(
          foregroundPainter: _Holes(c.line),
          child: DecoratedBox(
            decoration: ShapeDecoration(color: c.surface, shape: const _Half(top: false)),
            child: body,
          ),
        ),
      ],
    );
  }
}

/// One half of a ticket, with quarter circles missing where it meets the other.
class _Half extends ShapeBorder {
  const _Half({required this.top});

  final bool top;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    const r = Radius.circular(Corners.card), b = Radius.circular(TicketPaper._bite);
    const bite = TicketPaper._bite;
    final path = Path();
    if (top) {
      path
        ..moveTo(rect.left, rect.bottom - bite)
        ..lineTo(rect.left, rect.top + r.y)
        ..arcToPoint(Offset(rect.left + r.x, rect.top), radius: r)
        ..lineTo(rect.right - r.x, rect.top)
        ..arcToPoint(Offset(rect.right, rect.top + r.y), radius: r)
        ..lineTo(rect.right, rect.bottom - bite)
        ..arcToPoint(Offset(rect.right - bite, rect.bottom), radius: b, clockwise: false)
        ..lineTo(rect.left + bite, rect.bottom)
        ..arcToPoint(Offset(rect.left, rect.bottom - bite), radius: b, clockwise: false);
    } else {
      path
        ..moveTo(rect.left + bite, rect.top)
        ..lineTo(rect.right - bite, rect.top)
        ..arcToPoint(Offset(rect.right, rect.top + bite), radius: b, clockwise: false)
        ..lineTo(rect.right, rect.bottom - r.y)
        ..arcToPoint(Offset(rect.right - r.x, rect.bottom), radius: r)
        ..lineTo(rect.left + r.x, rect.bottom)
        ..arcToPoint(Offset(rect.left, rect.bottom - r.y), radius: r)
        ..lineTo(rect.left, rect.top + bite)
        ..arcToPoint(Offset(rect.left + bite, rect.top), radius: b, clockwise: false);
    }
    return path..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

class _Holes extends CustomPainter {
  _Holes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = color;
    const from = TicketPaper._bite + 9;
    final room = size.width - from * 2;
    final n = (room / 8).floor();
    for (var i = 0; i <= n; i++) {
      canvas.drawCircle(Offset(from + room * i / n, 0), 1.5, dot);
    }
  }

  @override
  bool shouldRepaint(_Holes old) => old.color != color;
}

/// "Pune to Rajmachi", with the road between them.
class FromTo extends ConsumerWidget {
  const FromTo({required this.from, required this.trekId, super.key});

  /// A city.
  final String from;
  final String? trekId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final trek = trekId == null ? null : ref.watch(trekByIdProvider(trekId!));
    final to = trek?.name ?? 'The trailhead';
    return Semantics(
      label: 'From $from to $to',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          Widget end(String caption, String name, CrossAxisAlignment side) => Column(
            crossAxisAlignment: side,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(caption, style: Type.caption.soft(context)),
              const SizedBox(height: 2),
              Text(
                name,
                textAlign: side == CrossAxisAlignment.end ? TextAlign.right : TextAlign.left,
                style: Type.title.ink(context),
              ),
            ],
          );
          // Large letters get one place per line.
          if (MediaQuery.textScalerOf(context).scale(1) > 1.25 || box.maxWidth < 250) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                end('From', from, CrossAxisAlignment.start),
                const SizedBox(height: 10),
                end('To', to, CrossAxisAlignment.start),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .40),
                child: end('From', from, CrossAxisAlignment.start),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 23, 14, 0),
                  child: CustomPaint(
                    size: const Size(double.infinity, 18),
                    painter: _Road(c.inkFaint, c.sun),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .44),
                child: end('To', to, CrossAxisAlignment.end),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A dashed road that climbs to a small summit.
class _Road extends CustomPainter {
  _Road(this.line, this.flag);

  final Color line;
  final Color flag;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height * .62;
    final pen = Paint()
      ..color = line
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final end = size.width - 13;
    for (var x = 2.0; x < end - 4; x += 8) {
      canvas.drawLine(Offset(x, mid), Offset(math.min(x + 3, end - 4), mid), pen);
    }
    canvas.drawPath(
      Path()
        ..moveTo(end - 2, mid + 4.5)
        ..lineTo(end + 5, mid - 7)
        ..lineTo(end + 12, mid + 4.5)
        ..close(),
      Paint()
        ..color = flag
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Road old) => old.line != line || old.flag != flag;
}

/// When, how, and how many can still come.
class PlanFacts extends ConsumerWidget {
  const PlanFacts(this.plan, {this.dated = true, super.key});

  final BuddyPlan plan;

  /// False where the day is a heading already.
  final bool dated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(clockProvider)().daysUntil(plan.date);
    final free = plan.seatsLeft;
    return Wrap(
      spacing: 28,
      runSpacing: 14,
      children: [
        if (dated)
          _Fact('${days < 0 ? 'Left' : 'Leaves'} ${untilWords(days)}', Format.day(plan.date)),
        _Fact('By', plan.mode),
        _Fact('Seats left', free == 0 ? 'None' : '$free of ${plan.seats}'),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.caption, this.value);

  final String caption;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(caption, style: Type.caption.soft(context)),
        const SizedBox(height: 2),
        Text(value, style: Type.heading.ink(context)),
      ],
    ),
  );
}

/// "today", "tomorrow", "in 7 days", and for a day that has passed "yesterday"
/// or "2 days ago".
String untilWords(int days) => switch (days) {
  0 => 'today',
  1 => 'tomorrow',
  -1 => 'yesterday',
  < 0 => '${-days} days ago',
  _ => 'in $days days',
};
