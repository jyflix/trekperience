import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/announcement_banner.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'person_sheet.dart';
import 'today_ahead.dart';
import 'today_parts.dart';

/// Whether the signed-in leader is paused. The store then tells them nothing
/// about their people, so whatever goes by the roster would say that nobody has
/// come. That is worse than nothing while a group is out.
final isPausedProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider)?.suspended ?? false,
);

/// The home of a leader who is paused and still has a batch.
class TodayPaused extends StatelessWidget {
  const TodayPaused({required this.batch, required this.trek, required this.now, super.key});

  final Batch batch;
  final Trek trek;
  final DateTime now;

  @override
  Widget build(BuildContext context) => TabPage(
    header: HillHeader(
      trek: trek,
      now: now,
      title: trek.name,
      detail: Format.range(batch.start, batch.end),
      hill: null,
    ),
    children: Ascend.all([
      const SizedBox(height: 18),
      const Announcements(),
      HandOver(batch, now: now),
      const SizedBox(height: 22),
      WeatherLine(trek, now: now),
    ]),
  );
}

/// What a paused leader can still do for their batch, and who has to hear of it.
class HandOver extends ConsumerWidget {
  const HandOver(this.batch, {required this.now, super.key});

  final Batch batch;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organiser = ref.watch(userByIdProvider(batch.organiserId));
    final isOut = now.daysUntil(batch.start) <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          isOut ? 'Your group still needs you' : 'Your batch needs a leader',
          padding: const EdgeInsets.only(top: 14, bottom: 8),
        ),
        Text(
          isOut
              ? 'The app shows you no names and takes no counts for now. Count your people by '
                    'hand, and stay with them until somebody has taken over. Ask the organiser who '
                    'that will be.'
              : 'The organiser has been told that you cannot lead it for now. Talk to them about '
                    'who goes instead.',
          style: Type.body.ink(context),
        ),
        if (organiser != null && organiser.phone.isNotEmpty) ...[
          const SizedBox(height: 14),
          RowGroup(
            children: [
              CallRow.of(
                name: organiser.company ?? organiser.name,
                who: 'Organiser',
                number: organiser.phone,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
