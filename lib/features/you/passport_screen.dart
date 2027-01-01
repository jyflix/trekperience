import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/map/india_map.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/clock.dart';
import '../../data/store/guard.dart';
import '../../data/store/journal.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'level_climb.dart';
import 'passport_book.dart';
import 'passport_stones.dart';
import 'passport_words.dart';
import 'ritu_wheel.dart';
import 'you_walks.dart';

/// Your passport: the book with a stamp for every trek, then the milestones it
/// adds up to.
class PassportScreen extends ConsumerWidget {
  const PassportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    if (me == null) return const TrailPage(title: 'Passport', children: []);
    final passport = ref.watch(passportProvider);
    final walked = [
      for (final log in ref.watch(myLogsProvider))
        if (log.finished && !log.simulated) log,
    ];
    bool isBig(Milestone m) => m.id.startsWith('alt-') || m.id.startsWith('km-');
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
      child: child,
    );
    return TrailPage(
      title: 'Passport',
      padding: EdgeInsets.zero,
      children: [
        PassportBook(key: ValueKey(me.id), me: me),
        if (passport.stamps.isEmpty) inset(const _FirstStamp()),
        const SizedBox(height: 34),
        inset(LevelClimb(xp: me.xp)),
        inset(const SectionTitle('Next')),
        for (final milestone in nextMilestones(passport))
          inset(
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Pressable(
                onTap: () => openStone(context, milestone, passport),
                child: NextMilestone(milestone: milestone, passport: passport, isAlone: false),
              ),
            ),
          ),
        inset(const SectionTitle('By height and distance')),
        StoneRoadside(stones: passport.milestones.where(isBig).toList(), passport: passport),
        inset(const SectionTitle('Where you have walked')),
        inset(_WalkedMap(walked: walked, regions: passport.totals.regions)),
        inset(const SectionTitle('When you have walked')),
        inset(
          RituWheel(
            walked: {for (final log in walked) Ritu.of(log.startedAt.month)},
            today: ref.watch(todayProvider),
          ),
        ),
        inset(const SectionTitle('All the other stones')),
        inset(
          StoneField(
            stones: passport.milestones.where((m) => !isBig(m)).toList(),
            passport: passport,
          ),
        ),
      ],
    );
  }
}

/// What to do about an empty passport. It depends on what this role may do.
class _FirstStamp extends ConsumerWidget {
  const _FirstStamp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guard = ref.watch(guardProvider);
    final (words, label, route) = switch (guard.role) {
      Role.explorer => (
        'You can book a trek once you are trail-ready. It takes four short steps.',
        'Get trail-ready',
        Routes.trailReady,
      ),
      _ when guard.can(Permission.trackTreks) => (
        'Track a walk with the app, go with a batch, or write down a trek you did before.',
        'Write down a trek',
        Routes.journal,
      ),
      Role.member || Role.leader => ('Every trek you finish leaves a stamp.', null, null),
      _ => (
        'Members and leaders track treks. You are signed in for the other side of the work.',
        null,
        null,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        children: [
          Text(words, textAlign: TextAlign.center, style: Type.body.soft(context)),
          if (label != null && route != null) ...[
            const SizedBox(height: 16),
            SunButton(label: label, onPressed: () => context.push(route)),
          ],
        ],
      ),
    );
  }
}

/// India, with the states they have finished a trek in.
class _WalkedMap extends ConsumerWidget {
  const _WalkedMap({required this.walked, required this.regions});

  final List<TrekLog> walked;
  final Set<TrekRegion> regions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final states = {for (final log in walked) ?ref.watch(trekByIdProvider(log.trekId))?.state};
    final names = [
      for (final region in TrekRegion.values)
        if (regions.contains(region)) region.label,
    ];
    final words = regions.isEmpty
        ? 'States light up when you finish a trek in them. ${TrekRegion.values.length} regions wait.'
        : '${names.join(', ')}. ${regions.length} of ${TrekRegion.values.length} regions.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(words, style: Type.body.soft(context)),
        const SizedBox(height: 8),
        SizedBox(
          height: 350,
          child: IndiaMap(
            interactive: false,
            lit: {for (final state in states) ?IndiaGeometry.codeOf(state)},
            semanticLabel: states.isEmpty
                ? 'Map of India, no state lit yet'
                : 'Map of India with ${states.join(', ')} lit',
          ),
        ),
      ],
    );
  }
}
