import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/role_scene.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'person_bands.dart';
import 'person_concerns.dart';
import 'person_parts.dart';
import 'person_record.dart';
import 'person_stone.dart';
import 'reason_sheet.dart';
import 'role_sheet.dart';
import 'stranded_batches.dart';

/// One person: who they are, what they have done, and the two things an admin
/// can do about it.
///
/// A new role is painted on their milestone, and the country behind it becomes
/// the one that role looks out on.
class PersonScreen extends ConsumerStatefulWidget {
  const PersonScreen({required this.userId, super.key});

  final String userId;

  @override
  ConsumerState<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends ConsumerState<PersonScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Back to the milestone, where the change is going to show.
  Future<void> _toStone() => _scroll.glideTo(0);

  Future<void> _changeRole(AppUser user) async {
    final role = await pickRole(context, user: user, concerns: (to) => _concerns(user, to));
    if (role == null || !mounted) return;
    final users = ref.read(usersProvider.notifier);
    await _toStone();
    // Whoever has gone back meanwhile has decided all the same.
    if (!mounted) {
      refusalOf(() => users.setRole(user.id, role));
      return;
    }
    if (!attemptDo(context, () => users.setRole(user.id, role))) return;
    Haptics.land();
    showToast(context, '${user.firstName} is now ${role.withArticle} and has been told.');
  }

  Future<void> _suspend(AppUser user) async {
    final reason = await askReason(
      context,
      title: 'Suspend ${user.firstName}?',
      explain:
          'They can look around, cancel their own trips and send an SOS, nothing else. They read '
          'the reason you give.',
      concerns: concernsOf(ref, user, user.copyWith(suspended: true)),
      ideas: const ['Selling something that is not real', 'Abuse at the campfire', 'A false SOS'],
      action: 'Suspend ${user.firstName}',
    );
    if (reason != null && mounted) await _setSuspended(user, true, reason);
  }

  Future<void> _restore(AppUser user) async {
    final reason = await askReason(
      context,
      title: 'Let ${user.firstName} back in?',
      explain: 'Everything works for them again. They read what you write here.',
      ideas: const ['Thank you for explaining', 'It was a misunderstanding', 'The time is over'],
      action: 'Restore ${user.firstName}',
      danger: false,
    );
    if (reason != null && mounted) await _setSuspended(user, false, reason);
  }

  Future<void> _setSuspended(AppUser user, bool suspended, String reason) async {
    final users = ref.read(usersProvider.notifier);
    await _toStone();
    if (!mounted) {
      refusalOf(() => users.setSuspended(user.id, suspended, reason: reason));
      return;
    }
    final done = attemptDo(context, () => users.setSuspended(user.id, suspended, reason: reason));
    if (!done) return;
    Haptics.land();
    showToast(
      context,
      '${user.firstName} ${suspended ? 'is suspended' : 'is back'} and has been told why.',
    );
  }

  /// What a change of role would leave undone.
  List<String> _concerns(AppUser user, Role to) {
    final asked = switch (to) {
      Role.leader => ApprovalKind.leaderRole,
      Role.organiser => ApprovalKind.organiserRole,
      _ => null,
    };
    final paper = ref
        .read(approvalsProvider)
        .any((paper) => paper.userId == user.id && paper.isPending && paper.kind == asked);
    final admins = ref.read(usersProvider).where((other) => other.role == Role.admin).length;
    return [
      if (paper)
        'They have asked for this, and the paper is waiting in Approvals. A yes there also keeps '
            'their certificates.',
      ...concernsOf(ref, user, user.copyWith(role: to)),
      if (to == Role.admin)
        'There would be ${admins + 1} admins, and each of them can change the others.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userByIdProvider(widget.userId));
    if (user == null) {
      return TrailPage(
        title: 'Not here',
        children: [
          EmptyState(
            title: 'This person is gone',
            message: 'Their account is no longer on this device.',
            action: 'Back',
            onAction: () => context.pop(),
          ),
        ],
      );
    }
    final record = ref.watch(personRecordProvider(user.id));
    final itsMe = ref.watch(currentUserProvider)?.id == user.id;
    return Scaffold(
      // Down here rather than in the body, so that a message about what was
      // just done does not cover it.
      bottomNavigationBar: BottomDock(
        child: itsMe
            ? Text(
                'This is your own account. Another admin has to change it, so that there is '
                'always one left.',
                style: Type.small.ink(context),
                textAlign: TextAlign.center,
              )
            : _Decide(
                suspended: user.suspended,
                onRole: () => _changeRole(user),
                onSuspend: () => user.suspended ? _restore(user) : _suspend(user),
              ),
      ),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SceneHeader(
            scene: user.role.scene,
            title: user.name,
            detail: [
              if (user.city.isNotEmpty) user.city,
              'here since ${Format.monthShort(user.joined.month)} ${user.joined.year}',
            ].join(', '),
            height: 372,
            foot: Center(child: PersonStone(user)),
            wrapScene: (diorama) => AnimatedSwitcher(
              duration: Motion.grand,
              transitionBuilder: plainFade,
              layoutBuilder: (now, before) =>
                  Stack(fit: StackFit.expand, children: [...before, ?now]),
              child: KeyedSubtree(key: ValueKey(user.role), child: diorama),
            ),
          ),
          SliverPadding(
            padding: Space.pageOf(context).copyWith(top: 14, bottom: 46),
            sliver: SliverList.list(
              children: [
                PersonBands(user),
                PersonFigures(record),
                StrandedBatches(user.id),
                if (record.leadingLater.isNotEmpty || record.booked.isNotEmpty) ...[
                  const SectionTitle('Coming up'),
                  PersonAhead(record),
                ],
                const SectionTitle('About them'),
                PersonFacts(user, record),
                if (record.deeds.isNotEmpty) ...[
                  const SectionTitle('What they did here'),
                  DeedList(record.deeds),
                ],
                const SizedBox(height: 26),
                Text(
                  'Health notes and emergency contacts are not shown here. The leader and the '
                  'organiser of a batch see them, and so do you when an incident is about them.',
                  style: Type.small.soft(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Decide extends StatelessWidget {
  const _Decide({required this.suspended, required this.onRole, required this.onSuspend});

  final bool suspended;
  final VoidCallback onRole;
  final VoidCallback onSuspend;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.35,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: QuietButton(label: 'Change role', onPressed: onRole, expand: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: QuietButton(
              label: suspended ? 'Restore' : 'Suspend',
              danger: !suspended,
              onPressed: onSuspend,
              expand: true,
            ),
          ),
        ],
      ),
    ),
  );
}
