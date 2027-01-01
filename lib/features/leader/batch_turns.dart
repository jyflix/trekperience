import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/headcounts.dart';
import '../../domain/domain.dart';
import 'batch_gaps.dart';
import 'leader_batches.dart';

/// The two moments a leader turns a batch over: setting off and coming home.
/// Neither can be taken back, so each says what it does and asks for a slide.

/// Puts [batch] on the trail. True when it is.
Future<bool> askToSetOff(BuildContext context, Batch batch) => _ask(
  context,
  batch,
  title: 'Start the trek',
  to: BatchStatus.onTrail,
  slide: 'Slide to start',
  done: 'You are on the trail',
  says: (here, _) =>
      'The batch goes on the trail with ${Format.plural(here, 'person', 'people')}. Health rounds, '
      'headcounts and briefings go by the itinerary from now on. Latecomers can still check in.',
);

/// Closes [batch]. True when it is done.
Future<bool> askToClose(BuildContext context, Batch batch) => _ask(
  context,
  batch,
  title: 'Close the trek',
  to: BatchStatus.completed,
  slide: 'Slide to close',
  done: 'The trek is closed',
  says: (here, missing) =>
      '${missing.isEmpty ? '' : '${nameList(missing)} ${missing.length == 1 ? 'was' : 'were'} '
                'missing at the last count, and nobody has counted them since.\n\n'}'
      'It ends the batch for good and stamps the passport of the '
      '${Format.plural(here, 'person', 'people')} who checked in, and yours. Close it when the '
      'last one is down and accounted for.',
);

Future<bool> _ask(
  BuildContext context,
  Batch batch, {
  required String title,
  required BatchStatus to,
  required String slide,
  required String done,
  required String Function(int here, List<String> missing) says,
}) async {
  final turned = await showTrailSheet<bool>(
    context,
    title: title,
    builder: (_) => Consumer(
      builder: (context, ref, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            says(ref.watch(groupProvider(batch.id)).length, [
              for (final entry in ref.watch(missingProvider(batch.id))) entry.participant.name,
            ]),
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 22),
          SlideToConfirm(
            label: slide,
            doneLabel: done,
            onConfirmed: () async {
              final went = attemptDo(
                context,
                () => ref.read(batchesProvider.notifier).setStatus(batch.id, to),
              );
              if (went) {
                Haptics.strike();
                // Long enough to read that it is done.
                await Future<void>.delayed(const Duration(milliseconds: 700));
                if (context.mounted) Navigator.of(context).pop(true);
              }
              return went;
            },
          ),
        ],
      ),
    ),
  );
  return turned ?? false;
}
