import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'application_paper.dart';
import 'decided_list.dart';
import 'listing_paper.dart';
import 'paper_stack.dart';
import 'reason_sheet.dart';
import 'role_words.dart';

/// Requests as a pile of papers, the one that has waited longest on top.
///
/// Drag it to the right to approve and to the left to refuse, or use the
/// buttons: the stamp comes down either way.
class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  final _desk = PaperDesk();
  bool _decided = false;

  /// The requests that were put under the pile, first one first.
  final _under = <String>[];

  /// Longest waiting first, apart from those the admin wants to come back to.
  List<Approval> _pile(List<Approval> waiting) => [
    for (final approval in waiting)
      if (!_under.contains(approval.id)) approval,
    for (final id in _under) ...waiting.where((approval) => approval.id == id),
  ];

  @override
  void dispose() {
    _desk.dispose();
    super.dispose();
  }

  Future<bool> _decide(Approval approval, {required bool yes}) async {
    String reason = '';
    if (!yes) {
      final given = await _askWhy(approval);
      if (given == null) return false;
      reason = given;
    } else if (approval.kind != ApprovalKind.trekListing) {
      final sure = await showTrailSheet<bool>(
        context,
        title: _question(approval),
        builder: (_) => _SureAboutRole(approval),
      );
      if (sure != true) return false;
    }
    if (!mounted) return false;
    return attemptDo(
      context,
      () => ref.read(approvalsProvider.notifier).decide(approval.id, yes, reason),
    );
  }

  String _question(Approval approval) {
    final name = ref.read(userByIdProvider(approval.userId))?.name ?? 'them';
    return 'Make $name ${(approval.kind == ApprovalKind.leaderRole ? Role.leader : Role.organiser).withArticle}?';
  }

  Future<String?> _askWhy(Approval approval) {
    final who = ref.read(userByIdProvider(approval.userId))?.firstName ?? 'They';
    final what = approval.trekId == null
        ? null
        : ref.read(trekByIdProvider(approval.trekId!))?.name;
    return askReason(
      context,
      title: what == null ? 'Why not?' : 'Why not list $what?',
      explain: '$who gets this as a notice, word for word.',
      ideas: switch (approval.kind) {
        ApprovalKind.leaderRole => const [
          'Please send a copy of your certificate first.',
          'We need a wilderness first aid certificate.',
          'Please assist on a few batches first, then ask again.',
        ],
        ApprovalKind.organiserRole => const [
          'Please send copies of your registrations first.',
          'We could not confirm the registration.',
        ],
        ApprovalKind.trekListing => const [
          'Please add where the facts come from and when you checked them.',
          'Please add a safety note and the months to avoid.',
          'The days and the distance do not add up yet.',
        ],
      },
      action: 'Refuse and tell $who',
    );
  }

  @override
  Widget build(BuildContext context) {
    final waiting = ref.watch(pendingApprovalsProvider);
    final me = ref.watch(currentUserProvider);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            // On a short phone the paper needs the room more than a title does:
            // the tab below already says where you are.
            final room = box.maxHeight - MediaQuery.paddingOf(context).bottom;
            final tight = room < MediaQuery.textScalerOf(context).scale(480);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!tight)
                  Padding(
                    padding: Space.pageOf(context).copyWith(top: 14),
                    child: Semantics(
                      header: true,
                      child: Text('Approvals', style: Type.display.ink(context)),
                    ),
                  ),
                Padding(
                  padding: Space.pageOf(context).copyWith(top: 14),
                  child: Segments<bool>(
                    options: {
                      false: waiting.isEmpty ? 'Waiting' : 'Waiting, ${waiting.length}',
                      true: 'Decided',
                    },
                    value: _decided,
                    onChanged: (decided) => setState(() => _decided = decided),
                  ),
                ),
                Expanded(
                  child: _decided
                      ? const DecidedList()
                      : _Waiting(
                          desk: _desk,
                          papers: _pile(waiting),
                          foot: '${Format.date(now)}${me == null ? '' : ', ${me.name}'}',
                          onDecide: _decide,
                          onPutUnder: (approval) => setState(
                            () => _under
                              ..remove(approval.id)
                              ..add(approval.id),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The pile and the two buttons under it, or a clear desk.
class _Waiting extends StatefulWidget {
  const _Waiting({
    required this.desk,
    required this.papers,
    required this.foot,
    required this.onDecide,
    required this.onPutUnder,
  });

  final PaperDesk desk;
  final List<Approval> papers;
  final String foot;
  final Future<bool> Function(Approval approval, {required bool yes}) onDecide;
  final ValueChanged<Approval> onPutUnder;

  @override
  State<_Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<_Waiting> {
  /// Whether the last paper has been carried off. Until then the desk is not
  /// clear, whatever the store says.
  late bool _clear = widget.papers.isEmpty;

  @override
  void didUpdateWidget(_Waiting old) {
    super.didUpdateWidget(old);
    if (widget.papers.isNotEmpty) _clear = false;
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnimatedSwitcher(
      duration: Motion.settle,
      transitionBuilder: plainFade,
      child: _clear
          ? ListView(
              key: const ValueKey('clear'),
              padding: Space.pageOf(context).copyWith(top: 12, bottom: bottom + 24),
              children: const [
                EmptyState(
                  title: 'The desk is clear',
                  message:
                      'Nobody is waiting for an answer. New leaders, organisers and treks '
                      'land here when they are sent in.',
                ),
              ],
            )
          : Padding(
              key: const ValueKey('pile'),
              padding: Space.pageOf(context).copyWith(top: 34, bottom: bottom + 12),
              child: Column(
                children: [
                  Expanded(
                    child: PaperStack<Approval>(
                      desk: widget.desk,
                      papers: widget.papers,
                      idOf: (approval) => approval.id,
                      foot: widget.foot,
                      onDecide: widget.onDecide,
                      onPutUnder: widget.onPutUnder,
                      onEmpty: () => setState(() => _clear = true),
                      builder: (context, approval, scroll) =>
                          approval.kind == ApprovalKind.trekListing
                          ? ListingPaper(approval, scroll: scroll)
                          : ApplicationPaper(approval, scroll: scroll),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _YesAndNo(widget.desk, more: widget.papers.length > 1),
                ],
              ),
            ),
    );
  }
}

/// The two answers, for anyone who would rather press than drag, and between
/// them a way to leave the answer for later.
class _YesAndNo extends StatelessWidget {
  const _YesAndNo(this.desk, {required this.more});

  final PaperDesk desk;

  /// Whether another paper lies under this one.
  final bool more;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.35,
    child: LayoutBuilder(
      builder: (context, box) {
        // What both need for the longer word, "Approve", to stay whole: its
        // button's margins, the gaps, and the round button between them.
        final word = MediaQuery.textScalerOf(context).scale(62);
        final bare = 2 * (word + 44) + (more ? 66 : 10);
        final roomy = box.maxWidth >= bare + 2 * 30;
        final stacked = more && box.maxWidth < bare;
        return ListenableBuilder(
          listenable: desk,
          builder: (context, _) {
            final later = RoundAction(
              icon: Icons.low_priority_rounded,
              label: 'Put it under the others',
              onPressed: desk.busy ? null : desk.putUnder,
            );
            final answers = IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: QuietButton(
                      label: 'Refuse',
                      icon: roomy ? Icons.close_rounded : null,
                      danger: true,
                      expand: true,
                      onPressed: desk.busy ? null : () => desk.decide(yes: false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (more && !stacked) ...[Center(child: later), const SizedBox(width: 10)],
                  Expanded(
                    child: SunButton(
                      label: 'Approve',
                      icon: roomy ? Icons.check_rounded : null,
                      onPressed: desk.busy ? null : () => desk.decide(yes: true),
                    ),
                  ),
                ],
              ),
            );
            return stacked
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [later, const SizedBox(height: 8), answers],
                  )
                : answers;
          },
        );
      },
    ),
  );
}

/// The last look before a role changes hands.
class _SureAboutRole extends StatelessWidget {
  const _SureAboutRole(this.approval);

  final Approval approval;

  @override
  Widget build(BuildContext context) {
    final to = approval.kind == ApprovalKind.leaderRole ? Role.leader : Role.organiser;
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'They can ${_list(roleChange(Role.member, to).gains)} from this moment on. '
          'To undo it, change their role on their page.',
          style: Type.body.copyWith(color: c.inkSoft),
        ),
        const SizedBox(height: 22),
        SunButton(
          label: 'Make them ${to.withArticle}',
          icon: Icons.check_rounded,
          onPressed: () => Navigator.pop(context, true),
        ),
        const SizedBox(height: 10),
        QuietButton(label: 'Not yet', expand: true, onPressed: () => Navigator.pop(context)),
      ],
    );
  }

  static String _list(List<String> items) {
    final lower = [for (final item in items) item[0].toLowerCase() + item.substring(1)];
    return Format.list(lower);
  }
}
