import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/passport_paper.dart';
import '../../common/stamp_art.dart';
import '../../common/units.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/journal.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'milestone_stone.dart';
import 'passport_words.dart';
import 'seen_stamps.dart';
import 'skyline_strip.dart';

/// The open passport in short: the last stamps, and what comes next.
class PassportSlip extends ConsumerWidget {
  const PassportSlip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passport = ref.watch(passportProvider);
    final fresh = {for (final stamp in ref.watch(freshStampsProvider)) stamp.trekId};
    final next = nextMilestones(passport, take: 1).firstOrNull;
    final count = passport.stamps.length;
    final level = Level.fromXp(ref.watch(currentUserProvider)?.xp ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Passport'),
        Pressable(
          onTap: () => context.push(Routes.passport),
          depth: .02,
          label:
              'Open your passport, ${Format.plural(count, 'stamp')}'
              '${fresh.isEmpty ? '' : ', ${fresh.length} waiting to be stamped'}',
          focusRadius: Corners.cardAll,
          child: _Slip(stamps: passport.stamps.take(3).toList(), fresh: fresh),
        ),
        const SizedBox(height: 12),
        Text(switch (count) {
          0 => 'Each trek you finish leaves a stamp.',
          _ when fresh.isNotEmpty => 'Open it to get your new stamp.',
          _ => '${Format.plural(count, 'stamp')}. Your level is “${level.name}”.',
        }, style: Type.body.soft(context)),
        if (next != null) ...[
          const SizedBox(height: 18),
          MergeSemantics(
            child: NextMilestone(milestone: next, passport: passport),
          ),
        ],
      ],
    );
  }
}

/// A milestone not reached yet, and exactly what is missing.
class NextMilestone extends ConsumerWidget {
  const NextMilestone({
    required this.milestone,
    required this.passport,
    this.isAlone = true,
    super.key,
  });

  final Milestone milestone;
  final Passport passport;

  /// Whether it has to say itself that it comes next.
  final bool isAlone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feet = ref.feet;
    return Row(
      children: [
        MilestoneStone(milestone, feet: feet, width: 62),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_name(feet), style: Type.heading.ink(context)),
              const SizedBox(height: 3),
              Text(gapTo(milestone, passport, feet: feet), style: Type.body.soft(context)),
            ],
          ),
        ),
      ],
    );
  }

  String _name(bool feet) {
    final title = titleOf(milestone, feet: feet);
    if (!isAlone) return title;
    return title.endsWith('stone') ? 'Next, the $title' : 'Next, “$title”';
  }
}

class _Slip extends ConsumerWidget {
  const _Slip({required this.stamps, required this.fresh});

  final List<Stamp> stamps;

  /// Treks whose stamp is not struck yet, so only its place shows.
  final Set<String> fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth;
      final size = math.min(168.0, w * .415);
      final height = size * 1.16;
      // Close together, but every name stays readable.
      const places = [Offset(.60, .08), Offset(.295, .13), Offset(-.005, .03)];
      return ClipRRect(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(6),
          right: Radius.circular(18),
        ),
        child: SizedBox(
          width: w,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _SlipPaper())),
              ),
              if (stamps.isEmpty) const Positioned.fill(child: _NoStamp()),
              for (final (i, stamp) in stamps.indexed.toList().reversed)
                if (ref.watch(trekByIdProvider(stamp.trekId)) case final trek?)
                  Positioned(
                    left: w * places[i].dx,
                    top: size * places[i].dy,
                    child: fresh.contains(stamp.trekId)
                        ? StampPlace(trek: trek, size: size)
                        : StampMark(trek: trek, date: stamp.date, times: stamp.times, size: size),
                  ),
            ],
          ),
        ),
      );
    },
  );
}

/// A page with its spine on the left.
class _SlipPaper extends CustomPainter {
  const _SlipPaper();

  @override
  void paint(Canvas canvas, Size size) {
    paintPaper(canvas, Offset.zero & size, seed: 5);
    final fold = Rect.fromLTWH(0, 0, 26, size.height);
    canvas.drawRect(
      fold,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF6B5B3C).withValues(alpha: .34),
            const Color(0xFF6B5B3C).withValues(alpha: 0),
          ],
        ).createShader(fold),
    );
  }

  @override
  bool shouldRepaint(_SlipPaper old) => false;
}

class _NoStamp extends StatelessWidget {
  const _NoStamp();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 104,
      height: 132,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: StoneBorder(
          side: BorderSide(color: BookPaint.inkSoft.withValues(alpha: .45), width: 2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 22, 12, 8),
        child: Text(
          'Your first stamp goes here',
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          style: Type.smallStrong.copyWith(color: BookPaint.inkSoft),
        ),
      ),
    ),
  );
}

/// Every walk so far as one line of hills.
class JournalStrip extends ConsumerWidget {
  const JournalStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walks = [
      for (final log in ref.watch(myLogsProvider))
        if (!log.simulated) (log: log, trek: ref.watch(trekByIdProvider(log.trekId))),
    ];
    final totals = ref.watch(passportProvider).totals;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Journal'),
        Pressable(
          onTap: () => context.push(Routes.journal),
          depth: .02,
          label: 'Open your journal, ${Format.plural(walks.length, 'walk')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (walks.isNotEmpty) ...[
                SkylineStrip(walks: walks),
                Divider(height: 1, thickness: 1, color: context.palette.line),
                const SizedBox(height: 11),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text(
                      walks.isEmpty
                          ? 'Walks you track appear here. You can also write down one you did '
                                'before.'
                          : '${Format.plural(walks.length, 'walk')}, ${Format.km(totals.km.round())} '
                                'on foot and ${ref.altitude(totals.ascentM)} climbed.',
                      style: Type.body.soft(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded, color: context.palette.inkFaint, size: 22),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The papers a leader holds. They only get here through an admin.
class Certificates extends ConsumerWidget {
  const Certificates({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final held = ref.watch(currentUserProvider)?.certifications ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Certificates'),
        if (held.isNotEmpty)
          RowGroup(
            children: [
              for (final name in held)
                TrailRow(
                  leading: Icon(Icons.verified_outlined, size: 24, color: context.palette.good),
                  title: name,
                ),
            ],
          ),
        const SizedBox(height: 10),
        Text(
          held.isEmpty
              ? 'None on file. An admin adds them when they approve an application.'
              : 'Trekkers see these on your batches. Only an admin can add one.',
          style: Type.small.soft(context),
        ),
      ],
    );
  }
}
