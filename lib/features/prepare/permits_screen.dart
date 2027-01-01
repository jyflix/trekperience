import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/scenery/light.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/catalog/rules_data.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/prepare.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'checkpost.dart';
import 'checkpost_painter.dart';
import 'permit_check.dart';
import 'permit_rows.dart';

/// The papers a trek asks for. They stand for a barrier across the road, which
/// goes up a little with each one that is sorted out.
class PermitsScreen extends ConsumerWidget {
  const PermitsScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    if (trek == null) {
      return TrailPage(
        title: 'Permits',
        children: [
          EmptyState(
            title: 'This trek is gone',
            message: 'It is no longer in the catalogue. Pick another one to get ready for.',
            action: 'See all treks',
            onAction: () => context.go(Routes.explore),
          ),
        ],
      );
    }
    final today = ref.watch(todayProvider);
    final trip = ref.watch(
      myTripsProvider.select(
        (trips) => trips.where((t) => t.trek.id == trekId && t.isAhead(today)).firstOrNull,
      ),
    );
    final check = PermitCheck(
      trek,
      ref.watch(permitsDoneProvider(trekId)),
      month: trip?.batch.start.month ?? today.month,
    );
    final rules = rulesFor(trek);
    final height = (MediaQuery.sizeOf(context).height * .40).clamp(258.0, 340.0);

    Widget row(PermitAsk ask) => PermitRow(
      ask: ask,
      done: check.isDone(ask),
      onToggle: () => ref.read(permitsDoneProvider(trekId).notifier).toggle(ask.name),
    );

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SceneHeader(
            scene: trek.scene,
            height: height,
            kicker: Text(trek.name),
            title: 'Permits',
            detail: check.standing,
            wrapScene: (diorama) => Stack(
              fit: StackFit.expand,
              children: [
                diorama,
                CheckPost(
                  lift: check.lift,
                  open: check.isOpen,
                  board: trek.access.label,
                  boardTone: _boardTone(trek.access),
                  light: Light.at(trek.scene.hour, trek.scene.air),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: Space.page.copyWith(
              top: 18,
              bottom: 40 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList.list(
              children: Ascend.all([
                AccessLine(
                  label: trek.access.label,
                  tone: _tone(trek.access),
                  checked: _date(trek.checkedOn),
                ),
                const SizedBox(height: 12),
                if (trek.avoidMonths.contains(check.month)) ...[
                  Text(
                    'Not in ${Format.month(check.month)}: this trek is closed or unsafe then.',
                    style: Type.bodyStrong.ink(context),
                  ),
                  const SizedBox(height: 6),
                ],
                if (trek.accessNote.isNotEmpty) LongNote(trek.accessNote),
                if (check.everyone.isNotEmpty) ...[
                  const SectionTitle('What you need', padding: EdgeInsets.only(top: 26, bottom: 4)),
                  for (final ask in check.everyone) row(ask),
                ],
                if (check.some.isNotEmpty) ...[
                  const SectionTitle(
                    'Only if it applies to you',
                    padding: EdgeInsets.only(top: 26, bottom: 4),
                  ),
                  for (final ask in check.some) row(ask),
                ],
                if (trip != null && check.everyone.isNotEmpty)
                  TrailRow(
                    icon: Icons.forum_rounded,
                    title: 'Ask who arranges what',
                    detail: 'Your organiser may sort out some of these for the whole group.',
                    onTap: () => context.push(Routes.room(trip.batch.id)),
                  ),
                if (rules.isNotEmpty) ...[
                  SectionTitle(
                    'Rules in ${trek.state}',
                    padding: const EdgeInsets.only(top: 26, bottom: 4),
                  ),
                  for (final rule in rules) RuleRow(rule),
                ],
                const SectionTitle(
                  'Check again before you leave',
                  padding: EdgeInsets.only(top: 26, bottom: 6),
                ),
                Text(
                  'Notices change overnight, and this page cannot know. These are the pages it '
                  'was written from.',
                  style: Type.small.soft(context),
                ),
                const SizedBox(height: 6),
                for (final url in trek.sources) SourceRow(url),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  static BoardTone _boardTone(Access access) => switch (access) {
    Access.closed || Access.restricted => BoardTone.stop,
    Access.permitOnly || Access.seasonal => BoardTone.ask,
    Access.open => BoardTone.free,
  };

  static Tone _tone(Access access) => switch (access) {
    Access.closed => Tone.danger,
    Access.restricted => Tone.warn,
    Access.permitOnly || Access.seasonal => Tone.plain,
    Access.open => Tone.good,
  };

  /// "2027-01-01" as people write it, or null when nobody noted it down.
  static String? _date(String iso) => switch (DateTime.tryParse(iso)) {
    final day? => Format.date(day),
    null => null,
  };
}
