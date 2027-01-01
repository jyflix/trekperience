import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/stone_road.dart';
import '../../data/store/approvals.dart';
import '../../data/store/studio_draft.dart';
import '../../domain/domain.dart';

/// What a company with no batches sees: the way to its first group.
class FirstBatch extends ConsumerWidget {
  const FirstBatch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref
        .watch(myApprovalsProvider)
        .any((approval) => approval.kind == ApprovalKind.trekListing);
    final draft = ref.watch(waitingDraftProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text('Your first group is three steps away', style: Type.title.ink(context)),
        ),
        const SizedBox(height: 8),
        Text(
          'Open a date on a trek that is already here. People can book it as soon as you do.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 10),
        StoneRoad(
          cap: Role.organiser.cap,
          stops: [
            RoadStop(
              'Open a batch',
              icon: Icons.calendar_month_outlined,
              onTap: () => context.push(Routes.newBatch),
            ),
            const RoadStop('Find a leader', icon: Icons.person_search_outlined),
            const RoadStop('First booking', icon: Icons.confirmation_number_outlined),
          ],
        ),
        const SizedBox(height: 20),
        SunButton(label: 'Open a batch', onPressed: () => context.push(Routes.newBatch)),
        const SizedBox(height: 10),
        QuietButton(
          label: listed
              ? 'See your listing'
              : draft == null
              ? 'List a trek of your own'
              : 'Go on with ${draft.calledSoFar}',
          expand: true,
          onPressed: () {
            if (listed) return context.go(Routes.catalogue);
            ref.read(studioDraftProvider.notifier).makeRoom();
            context.push(Routes.studio);
          },
        ),
      ],
    );
  }
}
