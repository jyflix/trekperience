import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'desk_data.dart';
import 'running_time.dart';

/// The incident the desk has to take first, as large as it deserves, and the
/// other open ones under it.
class OverviewAlarm extends StatelessWidget {
  const OverviewAlarm(this.open, {super.key});

  /// In the order of [byDeskOrder], at least one.
  final List<Incident> open;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _First(open.first, key: ValueKey(open.first.id)),
      for (final incident in open.skip(1).take(2)) ...[
        const SizedBox(height: 8),
        _Another(incident),
      ],
      if (open.length > 3) ...[
        const SizedBox(height: 8),
        QuietButton(
          label: '${Format.plural(open.length - 3, 'more')} on the safety desk',
          onPressed: () => context.go(Routes.safety),
          expand: true,
        ),
      ],
    ],
  );
}

class _First extends ConsumerWidget {
  const _First(this.incident, {super.key});

  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final trek = incident.trekId == null ? null : ref.watch(trekByIdProvider(incident.trekId!));
    final waiting = incident.isUnanswered;
    final base = incident.isDrill ? c.info : c.danger;
    // Loud until somebody answers, then only firm.
    final fill = waiting ? base : (incident.isDrill ? c.infoWash : c.dangerWash);
    final ink = waiting ? (c.night ? c.ground : Colors.white) : c.ink;
    return MergeSemantics(
      child: Semantics(
        liveRegion: waiting,
        container: true,
        child: Pressable(
          onTap: () => context.push(Routes.incident(incident.id)),
          depth: .02,
          focusRadius: Corners.cardAll,
          child: ClipRRect(
            borderRadius: Corners.cardAll,
            child: ColoredBox(
              color: fill,
              child: _Beacon(
                color: ink,
                beating: waiting,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              [
                                if (incident.isDrill) 'Drill',
                                incident.kind.label,
                                incident.severity.label,
                              ].join('  ·  '),
                              style: Type.label.tint(ink),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              SinceWithin(
                                .4,
                                incident.createdAt,
                                style: Type.figure(waiting ? 38 : 26, weight: 700).tint(ink),
                              ),
                              const SizedBox(height: 3),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: MediaQuery.sizeOf(context).width * .4,
                                ),
                                child: Text(
                                  waiting ? 'not answered' : 'running',
                                  textAlign: TextAlign.end,
                                  style: Type.caption.tint(ink),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SnugText(incident.who, lines: null, style: Type.display.tint(ink)),
                      const SizedBox(height: 5),
                      Text(
                        [
                          incident.placeOf(trek, feet: ref.feet),
                          if (incident.isAboutOthers) 'raised by ${incident.reporterName}',
                        ].join(', '),
                        style: Type.bodyStrong.tint(ink),
                      ),
                      if (incident.note.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          incident.note,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: Type.body.tint(ink),
                        ),
                      ],
                      const SizedBox(height: 18),
                      _Way(
                        label: waiting ? 'Open and answer' : 'Open',
                        color: waiting ? ink : c.surface,
                        ink: waiting ? base : c.ink,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Looks like a button and is pressed with the whole card, so that a cold
/// thumb cannot miss it.
class _Way extends StatelessWidget {
  const _Way({required this.label, required this.color, required this.ink});

  final String label;
  final Color color;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 50),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(color: color, borderRadius: Corners.controlAll),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(label, style: Type.label.copyWith(fontSize: 16, color: ink)),
        ),
        const SizedBox(width: 8),
        Icon(Icons.arrow_forward_rounded, size: 20, color: ink),
      ],
    ),
  );
}

/// An open incident that is not the most pressing one.
class _Another extends ConsumerWidget {
  const _Another(this.incident);

  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final trek = incident.trekId == null ? null : ref.watch(trekByIdProvider(incident.trekId!));
    final step = incident.lastStep;
    final now = ref.watch(clockProvider)();
    final (wash, _) = (incident.isDrill ? Tone.info : Tone.danger).of(c);
    return Pressable(
      onTap: () => context.push(Routes.incident(incident.id)),
      depth: .015,
      focusRadius: Corners.cardAll,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 13, 14, 14),
        decoration: BoxDecoration(color: wash, borderRadius: Corners.cardAll),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${incident.isDrill ? 'Drill: ' : ''}${incident.kind.label}, '
                    '${incident.who}',
                    style: Type.bodyStrong.copyWith(color: c.ink, height: 1.25),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      trek?.name ?? 'Trek unknown',
                      if (incident.isUnanswered)
                        'not answered since ${Format.time(incident.createdAt)}'
                      else if (step != null)
                        '${step.status!.label.toLowerCase()} ${Format.ago(step.at, now)}',
                    ].join(', '),
                    style: Type.small.soft(context),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: c.inkSoft, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Rings that run out over the card from its clock, as from a beacon. They
/// stop once somebody has answered.
class _Beacon extends StatefulWidget {
  const _Beacon({required this.color, required this.beating, required this.child});

  final Color color;
  final bool beating;
  final Widget child;

  @override
  State<_Beacon> createState() => _BeaconState();
}

class _BeaconState extends State<_Beacon> with SingleTickerProviderStateMixin {
  late final _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  void _sync() {
    final run = widget.beating && !Motion.reduced(context);
    if (run && !_beat.isAnimating) _beat.repeat();
    if (!run && _beat.isAnimating) _beat.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Beacon old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (widget.beating)
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _Rings(_beat, widget.color))),
        ),
      widget.child,
    ],
  );
}

class _Rings extends CustomPainter {
  _Rings(this.beat, this.color) : super(repaint: beat);

  final Animation<double> beat;
  final Color color;

  static const _count = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final from = Offset(size.width - 62, 42);
    final reach = size.width * 1.05;
    for (var i = 0; i < _count; i++) {
      final t = (beat.value + i / _count) % 1;
      canvas.drawCircle(
        from,
        30 + reach * t,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14 + 26 * t
          ..color = color.withValues(alpha: .13 * (1 - t)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.color != color;
}
