import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/open_route.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'saved_stones.dart';
import 'trek_status.dart';

/// Treks kept for later: which of them can be walked soon, and which of two.
class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  /// Null until someone wants to compare.
  List<String>? _picked;

  void _pick(Trek trek) {
    final picked = [...?_picked];
    if (!picked.remove(trek.id)) {
      // A third one sends the first back to its row.
      if (picked.length == 2) picked.removeAt(0);
      picked.add(trek.id);
    }
    picked.length == 2 ? Haptics.land() : Haptics.tick();
    setState(() => _picked = picked);
  }

  void _remove(Trek trek) {
    final saved = ref.read(savedTreksProvider.notifier);
    if (!attemptDo(context, () => saved.toggle(trek.id))) return;
    showToast(
      context,
      '${trek.name} is no longer saved',
      action: 'Undo',
      onAction: () {
        // It may have been saved again on its own page meanwhile.
        if (!mounted || ref.read(savedTreksProvider).contains(trek.id)) return;
        attemptDo(context, () => ref.read(savedTreksProvider.notifier).toggle(trek.id));
      },
    );
  }

  Future<void> _compare(String a, String b) async {
    await context.push(Routes.compare(a, b));
    if (mounted) setState(() => _picked = null);
  }

  void _findMore() => openRoute(context, Routes.explore);

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(todayProvider).month;
    final ids = ref.watch(savedTreksProvider);
    final treks = [
      for (final trek in ref.watch(liveTreksProvider))
        if (ids.contains(trek.id))
          (
            trek: trek,
            dates: ref.watch(openDatesProvider(trek.id)),
            going: ref.watch(goingProvider(trek.id)),
          ),
    ]..sort((x, y) => bySooner(x, y, month));
    final hidden = ids.length - treks.length;
    if (treks.isEmpty) {
      return TrailPage(
        title: 'Saved',
        children: [
          EmptyState(
            title: hidden == 0 ? 'Nothing saved yet' : 'Not listed at the moment',
            message: hidden == 0
                ? 'Tap the heart on a trek and it waits for you here, with its next dates. Save two '
                      'and you can compare them.'
                : 'What you saved has been taken off the list for now. It comes back here when it '
                      'is listed again.',
            action: 'Find a trek',
            onAction: _findMore,
          ),
        ],
      );
    }
    final hurry = [
      for (final saved in treks)
        if (saved.going == null && shutNote(saved.trek) == null)
          if (saved.dates.firstOrNull case final date? when date.seats <= fewSeats)
            (trek: saved.trek, date: date),
    ];
    final bookable = treks.where((saved) => saved.dates.isNotEmpty).length;
    return TrailPage(
      title: 'Saved',
      lede: bookable == 0
          ? '${Format.plural(treks.length, 'trek')}, none with a date on sale yet.'
          : '${Format.plural(treks.length, 'trek')}, $bookable with dates on sale.',
      bottom: treks.length < 2 ? null : _dock([for (final saved in treks) saved.trek.id]),
      children: [
        for (final (i, last) in hurry.take(2).indexed)
          Ascend(
            order: i,
            child: _LastSeats(trek: last.trek, date: last.date),
          ),
        if (hurry.isNotEmpty) const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SavedStones(
            treks: [for (final saved in treks) saved.trek],
            month: month,
            picked: _picked,
            onPick: _pick,
            onHold: _pick,
            onRemove: _remove,
            onFindMore: _findMore,
          ),
        ),
        if (hidden > 0)
          Text(
            '${Format.plural(hidden, 'more trek')} you saved ${hidden == 1 ? 'is' : 'are'} not '
            'listed at the moment.',
            style: Type.small.soft(context),
          ),
      ],
    );
  }

  Widget _dock(List<String> ids) {
    final picked = _picked;
    return AnimatedSwitcher(
      duration: Motion.base,
      transitionBuilder: plainFade,
      child: picked == null
          ? QuietButton(
              key: const ValueKey('start'),
              label: ids.length == 2 ? 'Compare the two' : 'Compare two',
              icon: Icons.compare_rounded,
              expand: true,
              onPressed: () =>
                  ids.length == 2 ? _compare(ids.first, ids.last) : setState(() => _picked = []),
            )
          : Row(
              key: const ValueKey('choose'),
              children: [
                Expanded(
                  child: SunButton(
                    label: switch (picked.length) {
                      0 => 'Choose two',
                      1 => 'Choose one more',
                      _ => 'Compare these two',
                    },
                    onPressed: picked.length == 2
                        ? () => _compare(picked.first, picked.last)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                RoundAction(
                  icon: Icons.close_rounded,
                  label: 'Stop choosing',
                  size: 50,
                  onPressed: () => setState(() => _picked = null),
                ),
              ],
            ),
    );
  }
}

/// A saved trek and what decides where it stands.
typedef SavedTrek = ({Trek trek, List<OpenDate> dates, DateTime? going});

/// Trips and dates first, soonest first. Then what is in season, then what
/// comes into season next, and at the end what nobody may walk now.
int bySooner(SavedTrek x, SavedTrek y, int month) {
  int rank(SavedTrek saved) {
    if (saved.going != null) return 0;
    if (shutNote(saved.trek) != null) return 20;
    if (saved.dates.isNotEmpty) return 1;
    // Months until it is worth going, at most eleven.
    for (var wait = 0; wait < 12; wait++) {
      if (saved.trek.isInSeason((month - 1 + wait) % 12 + 1)) return 2 + wait;
    }
    return 15;
  }

  final byRank = rank(x).compareTo(rank(y));
  if (byRank != 0) return byRank;
  DateTime? day(SavedTrek saved) => saved.going ?? saved.dates.firstOrNull?.batch.start;
  final byDay = switch ((day(x), day(y))) {
    (final a?, final b?) => a.compareTo(b),
    _ => 0,
  };
  return byDay != 0 ? byDay : x.trek.name.compareTo(y.trek.name);
}

/// "1 seat left on Rajmachi", and the way to it.
class _LastSeats extends ConsumerWidget {
  const _LastSeats({required this.trek, required this.date});

  final Trek trek;
  final OpenDate date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final canBook = RolePolicy.can(ref.watch(roleProvider), Permission.bookTreks);
    final batch = date.batch;
    final title = '${Format.plural(date.seats, 'seat')} left on ${trek.name}';
    final detail = '${Format.day(batch.start)}, ${Format.inr(batch.priceInr)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: () =>
            context.push(canBook ? Routes.book(trek.id, batchId: batch.id) : Routes.trek(trek.id)),
        depth: .015,
        label: '$title. $detail',
        focusRadius: Corners.cardAll,
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.warnWash, borderRadius: Corners.cardAll),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
            child: Row(
              children: [
                Icon(Icons.hourglass_bottom_rounded, size: 21, color: c.warn),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Type.bodyStrong.ink(context).copyWith(height: 1.25)),
                      const SizedBox(height: 2),
                      Text(detail, style: Type.small.ink(context)),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, size: 22, color: c.warn),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
