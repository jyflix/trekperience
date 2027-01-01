import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'leader_batches.dart';

/// Opens a tool for counting or checking people on the batch it belongs to.
/// Where there is nobody to use it on, it says why and what would change that.
class BatchGate extends ConsumerWidget {
  const BatchGate({required this.batchId, required this.title, required this.builder, super.key});

  final String batchId;

  /// The name of the tool, for a page without people.
  final String title;
  final Widget Function(Batch batch, Trek trek) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(batchByIdProvider(batchId));
    final trek = batch == null ? null : ref.watch(trekByIdProvider(batch.trekId));
    if (batch == null || trek == null) {
      return ClosedPage(
        title: title,
        what: 'This batch is gone',
        why: 'It is not on the calendar any more. Your own batches are on the Roster tab.',
      );
    }
    if (batch.leaderId != ref.watch(currentUserProvider)?.id) {
      return ClosedPage(
        title: title,
        what: 'Someone else leads this batch',
        why: 'Only its leader sees who is on it, and only its leader can count and check them.',
      );
    }
    if (batch.isOver) {
      return ClosedPage(
        title: title,
        what: 'This trek is over',
        why:
            'It ended on ${Format.day(batch.end)}. What people told you about their health is '
            'closed again.',
      );
    }
    if (ref.watch(clockProvider)().daysUntil(batch.start) > 0) {
      return ClosedPage(
        title: title,
        what: 'Not before ${Format.day(batch.start)}',
        why: '${trek.name} has not started. Counts and health rounds begin once people check in.',
      );
    }
    if (ref.watch(groupProvider(batchId)).isEmpty) {
      return ClosedPage(
        title: title,
        what: 'Nobody is here yet',
        why:
            'Only people who have checked in are counted and checked. Scan the first pass and '
            'they appear here.',
        action: 'Scan a pass',
        onAction: () => context.push(Routes.scan),
      );
    }
    return builder(batch, trek);
  }
}

/// A page that cannot do its work right now.
class ClosedPage extends StatelessWidget {
  const ClosedPage({
    required this.title,
    required this.what,
    required this.why,
    this.action,
    this.onAction,
    super.key,
  });

  final String title, what, why;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: title,
    children: [EmptyState(title: what, message: why, action: action, onAction: onAction)],
  );
}
