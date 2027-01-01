import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/ready_steps.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/audit.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/revenue.dart';
import '../../data/store/settings.dart';
import '../../data/store/studio_draft.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// What stands between an explorer and their first trek.
class RoadToReady extends ConsumerWidget {
  const RoadToReady({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    if (me == null) return const SizedBox.shrink();
    final ready = TrailReady.of(me);
    final asked = ref
        .watch(myApprovalsProvider)
        .where((approval) => approval.isPending)
        .firstOrNull;
    void open() => context.push(Routes.trailReady);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('The road to trail-ready', padding: EdgeInsets.only(top: 26, bottom: 6)),
        Text(
          'Four short steps, so that a leader knows who is walking with them. After that you can '
          'book, track a walk and collect stamps.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 10),
        StoneRoad(
          cap: Role.member.cap,
          stops: [
            for (final step in ReadyStep.values)
              RoadStop(step.short, done: step.doneBy(me), icon: step.icon, onTap: open),
          ],
        ),
        const SizedBox(height: 18),
        SunButton(
          label: ready.done == 0 ? 'Start' : 'Go on, ${4 - ready.done} to go',
          onPressed: open,
        ),
        const SizedBox(height: 18),
        RowGroup(
          children: [
            TrailRow(
              icon: Icons.assignment_ind_outlined,
              title: asked == null ? 'Lead or organise treks' : 'Your application is being read',
              detail: asked == null
                  ? 'For people who already guide or run a trekking company'
                  : '${asked.kind.label}, sent ${Format.day(asked.submittedAt)}',
              onTap: () => context.push(Routes.apply),
            ),
          ],
        ),
      ],
    );
  }
}

/// The organiser's company: what is owed to it and who still needs a leader.
class CompanyDesk extends ConsumerWidget {
  const CompanyDesk({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final books = ref.watch(booksProvider);
    final now = ref.watch(todayProvider);
    final due = nextPayouts(books.batches, books.bookings, now);
    final sum = due.fold(0, (sum, payout) => sum + payout.amountInr);
    final leaderless = ref.watch(leaderlessProvider).length;
    final draft = ref.watch(waitingDraftProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(me?.company ?? 'Your company'),
        Figure(value: Format.inr(sum), label: 'On its way to you, in demo money', size: 46),
        const SizedBox(height: 14),
        RowGroup(
          children: [
            TrailRow(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Payouts',
              detail: due.isEmpty
                  ? 'Nothing due'
                  : 'Next: ${Format.inr(due.first.amountInr)} on ${Format.day(due.first.dueOn)}',
              onTap: () => context.push(Routes.payouts),
            ),
            TrailRow(
              icon: Icons.hiking_rounded,
              title: 'Assign leaders',
              detail: leaderless == 0
                  ? 'Every batch has one'
                  : '${Format.plural(leaderless, 'batch has', 'batches have')} nobody yet',
              onTap: () => context.push(Routes.assign),
            ),
            TrailRow(
              icon: draft == null ? Icons.add_road_rounded : Icons.edit_note_rounded,
              title: draft == null ? 'List a new trek' : 'Go on with ${draft.calledSoFar}',
              detail: draft == null
                  ? 'An admin reads it before it goes live'
                  : 'What you wrote has not been sent yet',
              onTap: () {
                ref.read(studioDraftProvider.notifier).makeRoom();
                context.push(Routes.studio);
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// The admin's switches as they stand, and the last thing anyone did.
class PlatformDesk extends ConsumerWidget {
  const PlatformDesk({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(flagsProvider);
    final last = ref.watch(auditProvider).firstOrNull;
    final reported = ref.watch(reportedPostsProvider).length;
    final now = ref.read(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('The platform now'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Lamp('Booking', on: flags.bookingOpen),
            _Lamp('Campfire', on: flags.campfireOpen),
            _Lamp('Sign-ups', on: flags.newSignups),
            _Lamp('SOS drill', on: flags.sosDrill, isNormal: !flags.sosDrill),
          ],
        ),
        const SizedBox(height: 16),
        RowGroup(
          children: [
            TrailRow(
              icon: Icons.toggle_on_outlined,
              title: 'Controls',
              detail: 'Open and close parts of the app',
              onTap: () => context.push(Routes.controls),
            ),
            TrailRow(
              icon: Icons.history_rounded,
              title: 'Audit trail',
              detail: last == null
                  ? 'Nothing recorded yet'
                  : '${last.text}. ${last.actorName}, ${Format.ago(last.at, now)}',
              onTap: () => context.push(Routes.audit),
            ),
            TrailRow(
              icon: Icons.campaign_outlined,
              title: 'Tell everyone',
              detail: 'Put a banner on people’s home',
              onTap: () => context.push(Routes.broadcast),
            ),
            TrailRow(
              icon: Icons.flag_outlined,
              title: 'Reported posts',
              detail: reported == 0 ? 'None waiting' : '$reported waiting for a decision',
              onTap: () => context.push(Routes.moderation),
            ),
          ],
        ),
      ],
    );
  }
}

class _Lamp extends StatelessWidget {
  const _Lamp(this.name, {required this.on, this.isNormal = true});

  final String name;
  final bool on, isNormal;

  @override
  Widget build(BuildContext context) => Tag(
    '$name ${on ? 'on' : 'off'}',
    tone: on && isNormal ? Tone.good : (isNormal ? Tone.plain : Tone.warn),
    icon: on ? Icons.check_circle_outline_rounded : Icons.remove_circle_outline_rounded,
  );
}
