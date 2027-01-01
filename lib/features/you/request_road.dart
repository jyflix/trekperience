import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/account_switcher.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';

/// An application on its way: sent, read, decided. It walks on by itself when
/// the decision comes in.
class RequestRoad extends ConsumerStatefulWidget {
  const RequestRoad({required this.request, this.isJustSent = false, super.key});

  final Approval request;

  /// Lets the road start walking in front of them.
  final bool isJustSent;

  @override
  ConsumerState<RequestRoad> createState() => _RequestRoadState();
}

class _RequestRoadState extends ConsumerState<RequestRoad> {
  late bool _isOnItsWay = !widget.isJustSent;

  @override
  void initState() {
    super.initState();
    if (_isOnItsWay) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _isOnItsWay = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final role = askedRole(request);
    final now = ref.read(clockProvider)();
    final isDecided = !request.isPending;
    final isApproved = request.decision == Decision.approved;
    final isRefused = request.decision == Decision.rejected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StoneRoad(
          cap: isRefused ? context.palette.inkFaint : role.cap,
          stone: 58,
          stops: [
            RoadStop(
              'Sent',
              done: _isOnItsWay,
              icon: Icons.mail_outline_rounded,
              detail: Format.ago(request.submittedAt, now),
            ),
            RoadStop(
              'Read',
              done: isDecided,
              icon: Icons.visibility_outlined,
              detail: isDecided ? null : 'Waiting',
            ),
            RoadStop(
              isApproved
                  ? 'Approved'
                  : isRefused
                  ? 'Not approved'
                  : 'Decided',
              done: isDecided,
              icon: isApproved
                  ? Icons.check_rounded
                  : isRefused
                  ? Icons.close_rounded
                  : Icons.gavel_rounded,
              detail: request.decidedAt == null ? null : Format.ago(request.decidedAt!, now),
            ),
          ],
        ),
        const SizedBox(height: 26),
        Text(switch (request.decision) {
          Decision.pending => 'Waiting for an admin',
          Decision.approved => 'You are ${role == Role.leader ? 'a trek leader' : 'an organiser'}',
          Decision.rejected => 'Not this time',
        }, style: Type.title.ink(context)),
        const SizedBox(height: 6),
        Text(switch (request.decision) {
          Decision.pending =>
            'They read what you wrote and may ask to see your papers. You get a notice when it '
                'is decided.',
          Decision.approved =>
            role == Role.leader
                ? 'Organisers can put you in charge of their batches now.'
                : 'Trekkers will see ${request.company ?? 'your name'} on every batch you open.',
          Decision.rejected => 'You can send another one when something has changed.',
        }, style: Type.body.soft(context)),
        if (request.reason.isNotEmpty) ...[
          const SizedBox(height: 18),
          Panel(
            color: isRefused ? context.palette.warnWash : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('What the admin wrote', style: Type.smallStrong.ink(context)),
                const SizedBox(height: 5),
                Text(request.reason, style: Type.body.ink(context)),
              ],
            ),
          ),
        ],
        const SectionTitle('What you sent'),
        RowGroup(
          children: [
            TrailRow(
              icon: role == Role.leader ? Icons.hiking_rounded : Icons.storefront_outlined,
              title: role.label,
              detail: request.company,
            ),
            for (final paper in request.documents)
              TrailRow(icon: Icons.description_outlined, title: paper),
            if (request.documents.isEmpty)
              const TrailRow(icon: Icons.description_outlined, title: 'No papers named'),
            if (request.note.isNotEmpty)
              TrailRow(icon: Icons.notes_rounded, title: 'Your note', detail: request.note),
          ],
        ),
        if (request.isPending) ...[
          const SizedBox(height: 26),
          Text(
            'In this demo you can be the admin as well. Switch to that account and decide it.',
            style: Type.small.soft(context),
          ),
          const SizedBox(height: 4),
          TrailRow(
            icon: Icons.swap_horiz_rounded,
            title: 'Switch account',
            onTap: () => showAccountSwitcher(context),
          ),
        ],
      ],
    );
  }
}

/// The role someone asked for.
Role askedRole(Approval request) =>
    request.kind == ApprovalKind.organiserRole ? Role.organiser : Role.leader;
