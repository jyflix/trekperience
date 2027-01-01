import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/approvals.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// What has been decided, the latest first, with the reason that was given.
class DecidedList extends ConsumerWidget {
  const DecidedList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decided = [
      for (final approval in ref.watch(approvalsProvider))
        if (approval.decidedAt != null) approval,
    ]..sort((a, b) => b.decidedAt!.compareTo(a.decidedAt!));
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    if (decided.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(Space.gutter, 12, Space.gutter, bottom),
        children: const [
          EmptyState(
            title: 'Nothing decided yet',
            message: 'Every yes and no stays here, with the reason that was given.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, bottom),
      itemCount: decided.length,
      separatorBuilder: (context, _) =>
          Divider(height: 1, thickness: 1, color: context.palette.line),
      itemBuilder: (context, i) => _Decided(decided[i]),
    );
  }
}

class _Decided extends ConsumerWidget {
  const _Decided(this.approval);

  final Approval approval;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final yes = approval.decision == Decision.approved;
    final name = ref.watch(userByIdProvider(approval.userId))?.name ?? 'Someone who has left';
    final by = ref.watch(userByIdProvider(approval.decidedById ?? ''))?.name;
    final trek = approval.trekId == null
        ? null
        : ref.watch(trekByIdProvider(approval.trekId!))?.name ?? 'A trek that is gone';
    return Semantics(
      container: true,
      child: TrailRow(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: yes ? c.good : c.danger, width: 2),
          ),
          child: Icon(
            yes ? Icons.check_rounded : Icons.close_rounded,
            size: 22,
            color: yes ? c.good : c.danger,
            semanticLabel: yes ? 'Approved' : 'Not approved',
          ),
        ),
        title: trek ?? name,
        detail: [
          '${trek == null ? approval.kind.label : 'New trek from $name'}, '
              '${yes ? 'approved' : 'not approved'} on ${Format.date(approval.decidedAt!)}'
              '${by == null ? '' : ' by $by'}',
          if (approval.reason.isNotEmpty) '“${approval.reason}”',
        ].join('\n'),
        onTap: () => context.push(
          trek != null && approval.trekId != null
              ? Routes.trek(approval.trekId!)
              : Routes.person(approval.userId),
        ),
      ),
    );
  }
}
