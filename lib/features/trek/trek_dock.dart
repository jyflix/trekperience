import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/open_route.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'cramped.dart';
import 'dock_plan.dart';

/// What it costs and the one button that is right for whoever is looking.
class TrekDock extends ConsumerWidget {
  const TrekDock({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final today = ref.watch(todayProvider);
    final booked = ref
        .watch(myTripsProvider)
        .where((trip) => trip.trek.id == trek.id && trip.isAhead(today));
    // Their own seat comes before one for somebody else.
    final trip = booked.where((trip) => trip.bookerGoes).firstOrNull ?? booked.firstOrNull;
    final plan = DockPlan.of(
      trek: trek,
      me: me,
      manages:
          me?.role == Role.organiser &&
          (trek.organiserId == me!.id ||
              ref.watch(myBatchesProvider).any((batch) => batch.trekId == trek.id)),
      bookingOpen: ref.watch(flagsProvider.select((flags) => flags.bookingOpen)),
      onSale: [
        for (final batch in ref.watch(openBatchesForProvider(trek.id)))
          (batch: batch, seats: ref.watch(seatsLeftProvider(batch.id))),
      ],
      month: today.month,
      mine: trip?.batch,
    );
    final price = plan.priceInr;
    return BottomDock(
      // It is always on screen, so it may not grow over the page.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: _Warned(
          warning: plan.warning,
          icon: trek.isClosed ? Icons.block_rounded : null,
          child: _Layout(
            words: switch (plan.action) {
              DockAction.openPass when !trip!.bookerGoes => (
                'Booked for ${Format.plural(trip.booking.heads, 'other', 'others')}',
                plan.reason,
              ),
              DockAction.openPass => ('You are going', plan.reason),
              _ when price == null => null,
              _ => ('From, per person', Format.inr(price)),
            },
            main: plan.action == DockAction.none
                ? _Reason(plan.reason, icon: trek.isClosed ? Icons.block_rounded : null)
                : SunButton(
                    label: plan.action.label,
                    onPressed: () => switch (plan.action) {
                      DockAction.manageDates => openRoute(context, Routes.batches),
                      DockAction.openPass => context.push(Routes.pass(trip!.booking.id)),
                      DockAction.chooseDate => context.push(Routes.book(trek.id)),
                      DockAction.getTrailReady => context.push(Routes.trailReadyFor(trek.id)),
                      DockAction.signIn => context.push(Routes.signIn),
                      DockAction.none => null,
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

/// Puts what somebody with a seat has to know above the way to their pass.
class _Warned extends StatelessWidget {
  const _Warned({required this.warning, required this.child, this.icon});

  final String? warning;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => warning == null
      ? child
      : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Reason(warning!, icon: icon),
            const SizedBox(height: 10),
            child,
          ],
        );
}

/// Side by side, or one above the other when there is no room for that.
class _Layout extends StatelessWidget {
  const _Layout({required this.words, required this.main});

  /// A label and its figure, such as the price.
  final (String, String)? words;
  final Widget main;

  @override
  Widget build(BuildContext context) {
    if (words == null) return main;
    final (label, figure) = words!;
    final cramped = isCramped(context);
    final parts = [
      Text(label, style: Type.small.soft(context)),
      Text(figure, style: Type.figure(24).ink(context), maxLines: 1),
    ];
    return cramped
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: parts.first),
                    const SizedBox(width: 12),
                    parts.last,
                  ],
                ),
              ),
              const SizedBox(height: 10),
              main,
            ],
          )
        : Row(
            children: [
              MergeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [parts.first, const SizedBox(height: 4), parts.last],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(child: main),
            ],
          );
  }
}

class _Reason extends StatelessWidget {
  const _Reason(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 46),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 22, color: context.palette.danger),
          const SizedBox(width: 12),
        ],
        Expanded(child: Text(text, style: Type.smallStrong.soft(context))),
      ],
    ),
  );
}
