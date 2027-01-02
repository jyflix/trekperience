import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/ui/layout.dart';
import '../../data/store/batches.dart';
import '../../data/store/bookings.dart';
import '../../data/store/guard.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'booking_dock.dart';
import 'booking_done.dart';
import 'booking_draft.dart';
import 'booking_gate.dart';
import 'booking_ridge.dart';
import 'date_step.dart';
import 'extras_step.dart';
import 'fare_lines.dart';
import 'pay_step.dart';
import 'people_step.dart';
import 'trip_lookup.dart';

/// Takes someone from "yes" to a pass in four stops: date, people, extras, pay.
class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({required this.trekId, this.batchId, super.key});

  final String trekId;

  /// Chosen before coming here, so already picked.
  final String? batchId;

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  static const _stops = ['Date', 'People', 'Extras', 'Pay'];

  final _pages = PageController();

  /// Where the group is on the ridge, in stops.
  final _at = ValueNotifier<double>(0);
  int _step = 0;

  /// What the store said no to, and the step that can put it right.
  ({int step, String text})? _trouble;
  bool _paying = false;
  String? _bookingId;

  String get _trekId => widget.trekId;

  @override
  void initState() {
    super.initState();
    _pages.addListener(() {
      // A gate that comes and goes again leaves two of them for a moment.
      if (_pages.positions.length == 1) _at.value = _pages.page ?? 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _pickFirst());
  }

  /// The date they came with, or the only one there is.
  void _pickFirst() {
    if (!mounted) return;
    final open = ref.read(openBatchesForProvider(_trekId));
    final draft = ref.read(bookingDraftProvider(_trekId).notifier);
    final given = open.where((batch) => batch.id == widget.batchId).firstOrNull;
    if (given != null && ref.read(seatsLeftProvider(given.id)) > 0) {
      draft.pickBatch(given.id);
    } else if (ref.read(draftBatchProvider(_trekId)) == null && open.length == 1) {
      if (ref.read(seatsLeftProvider(open.first.id)) > 0) draft.pickBatch(open.first.id);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _at.dispose();
    super.dispose();
  }

  void _goTo(int step, {String? trouble}) {
    if (_paying && trouble == null) return;
    setState(() {
      _step = step;
      _trouble = trouble == null ? null : (step: step, text: trouble);
    });
    Haptics.tap();
    if (!_pages.hasClients) return;
    final far = (step - _at.value).abs();
    if (Motion.reduced(context)) return _pages.jumpToPage(step);
    _pages
        .animateToPage(
          step,
          duration: Duration(milliseconds: 620 + (far * 160).round()),
          curve: Motion.cross,
        )
        // A tablet that was turned on the way has pages of another width by now.
        .whenComplete(() {
          if (mounted && _pages.hasClients && step == _step && _pages.page != step) {
            _pages.jumpToPage(step);
          }
        });
  }

  void _back() {
    if (_paying) return;
    if (_step > 0) {
      _goTo(_step - 1);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go(Routes.trek(_trekId));
    }
  }

  Future<bool> _pay(int totalInr) async {
    // They have gone back a step with a thumb on the slide. It answers that thumb
    // for as long as it takes to fade.
    if (_step != _stops.length - 1) return false;
    setState(() => _paying = true);
    // A bank would take about this long.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return false;
    final batch = ref.read(draftBatchProvider(_trekId));
    final draft = ref.read(bookingDraftProvider(_trekId));
    try {
      if (batch == null) {
        throw const StoreRefusal(Refusal.tooLate, 'These dates are no longer open.');
      }
      final booking = ref
          .read(bookingsProvider.notifier)
          .book(
            batchId: batch.id,
            people: ref.read(draftPeopleProvider(_trekId)),
            extras: draft.extras,
            paidWith: draft.paidWith,
            sureOfNames: draft.sureOfNames,
            promisedInr: totalInr,
          );
      setState(() => _bookingId = booking.id);
      ref.read(bookingDraftProvider(_trekId).notifier).clear();
      // Nobody who was taken off it can come back any more: it is paid for.
      dropToasts(ScaffoldMessenger.of(context));
      return true;
    } on StoreRefusal catch (refusal) {
      _refused(refusal, batch);
    } on PermissionDenied catch (denied) {
      showToast(context, deniedWords(denied), icon: Icons.lock_outline_rounded);
    }
    setState(() => _paying = false);
    return false;
  }

  /// Back to wherever this can be put right, with the store's own words.
  void _refused(StoreRefusal refusal, Batch? batch) {
    Haptics.strike();
    final text = '${refusal.message} Nothing was paid.';
    switch (refusal.reason) {
      case Refusal.soldOut when batch != null && ref.read(seatsLeftProvider(batch.id)) > 0:
      case Refusal.clash || Refusal.invalid:
        _goTo(1, trouble: text);
      case Refusal.soldOut || Refusal.tooLate || Refusal.notFound:
        ref.read(bookingDraftProvider(_trekId).notifier).dropBatch();
        _goTo(0, trouble: text);
      // Either the gate takes over, as for paused booking, a trek that was closed
      // or an account that was suspended. Or the price is another one now, and
      // that stands on this page.
      case _:
        setState(() => _trouble = (step: _step, text: text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final booked = _bookingId == null ? null : ref.watch(tripByIdProvider(_bookingId!));
    final trek = ref.watch(trekByIdProvider(_trekId));
    final stop = booked == null ? BookingStop.of(ref, trek) : null;
    return AnimatedSwitcher(
      duration: Motion.settle,
      transitionBuilder: plainFade,
      child: booked != null
          ? BookingDone(booked)
          : stop != null
          ? BookingGate(key: ValueKey(stop), stop: stop, trek: trek)
          : _flow(context, trek!),
    );
  }

  Widget _flow(BuildContext context, Trek trek) {
    // An organiser can call a batch off while somebody is filling this in.
    ref.listen(draftBatchProvider(_trekId), (before, now) {
      if (now != null || before == null || _step == 0 || _bookingId != null || _paying) return;
      _goTo(0, trouble: 'Those dates were just taken off. Pick another batch.');
    });
    final batch = ref.watch(draftBatchProvider(_trekId));
    final draft = ref.watch(bookingDraftProvider(_trekId));
    final people = ref.watch(draftPeopleProvider(_trekId));
    final heads = people.length;
    final lines = batch == null
        ? const <FareLine>[]
        : fareLines(batch, heads: heads == 0 ? 1 : heads, extras: draft.extras);
    final total = lines.fold(0, (sum, line) => sum + line.amountInr);
    String? troubleAt(int step) => _trouble?.step == step ? _trouble?.text : null;

    return PopScope(
      canPop: _step == 0 && !_paying,
      onPopInvokedWithResult: (left, _) {
        if (!left) _back();
      },
      child: Scaffold(
        bottomNavigationBar: _dock(
          context,
          batch: batch,
          people: people,
          total: total,
          lines: lines,
        ),
        body: Column(
          children: [
            BookingRidge(
              title: trek.name,
              scene: trek.scene,
              stops: _stops,
              at: _at,
              reached: _step,
              people: heads,
              mule: draft.extras.offloading,
              onStop: _goTo,
              onBack: _back,
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  DateStep(trek: trek, trouble: troubleAt(0)),
                  PeopleStep(trek: trek, trouble: troubleAt(1), onOtherDates: () => _goTo(0)),
                  ExtrasStep(trek: trek),
                  PayStep(trek: trek, trouble: troubleAt(3), onStep: _goTo),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dock(
    BuildContext context, {
    required Batch? batch,
    required List<Participant> people,
    required int total,
    required List<FareLine> lines,
  }) {
    final left = batch == null ? 0 : ref.watch(seatsLeftProvider(batch.id));
    final gap = ref.watch(draftGapProvider(_trekId));
    final me = people.where((person) => person.isSelf).firstOrNull;
    final (label, onNext) = switch (_step) {
      0 => left == 0 ? ('Pick a date', null) : ('Choose people', () => _goTo(1)),
      // The button always does the next thing that is missing.
      1 => switch (gap) {
        PeopleGap.nobody => ('Add someone', () => addSomeone(context, ref, _trekId)),
        PeopleGap.myAge => ('Add your age', () => editMe(context, ref, _trekId, me!)),
        PeopleGap.adult => ('Add an adult', () => addSomeone(context, ref, _trekId)),
        PeopleGap.seats => ('Choose extras', null),
        PeopleGap.twice => (
          'It is somebody else',
          () => ref.read(bookingDraftProvider(_trekId).notifier).trustNames(),
        ),
        null => ('Choose extras', () => _goTo(2)),
      },
      _ => ('Look it over', () => _goTo(3)),
    };
    return BookingDock(
      totalInr: batch == null ? null : total,
      heads: people.length,
      next: label,
      onNext: onNext,
      paying: _step == 3,
      onPay: () => _pay(total),
      onFare: () => showTrailSheet<void>(
        context,
        title: 'What it costs',
        builder: (_) => FareList(lines, total: total),
      ),
    );
  }
}
