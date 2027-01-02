import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/asks_first.dart';
import '../../common/attempt.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/batches.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'batch_detail.dart';
import 'batch_draft.dart';
import 'batch_form.dart';
import 'batch_form_parts.dart';
import 'batch_seed.dart';
import 'board_focus.dart';
import 'departures.dart';
import 'move_batch.dart';

/// Opens a new date, or changes one that has not left yet. A batch that is out,
/// over, walked or on a closed trek cannot be changed, so it is shown instead.
class BatchEditorScreen extends ConsumerStatefulWidget {
  const BatchEditorScreen({this.batchId, super.key});

  /// Null for a new batch.
  final String? batchId;

  @override
  ConsumerState<BatchEditorScreen> createState() => _BatchEditorScreenState();
}

class _BatchEditorScreenState extends ConsumerState<BatchEditorScreen> {
  final _parts = {for (final field in BatchField.values) field: GlobalKey()};
  final _price = TextEditingController();
  final _meeting = TextEditingController();
  final _note = TextEditingController();

  /// Null until a trek has been picked.
  BatchDraft? _draft;

  /// What the page started from, to know whether anything would be lost.
  BatchDraft? _first;

  /// The draft that waits while another trek is being chosen.
  BatchDraft? _kept;

  /// After one try at the button, whatever is missing says so.
  bool _tried = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final id = widget.batchId;
    if (id != null) {
      final d = ref.read(departureProvider(id));
      if (d != null) _take(BatchDraft.of(d.batch, d.trek));
      return;
    }
    final seed = ref.read(batchSeedProvider);
    final trek = seed.trekId == null ? null : ref.read(trekByIdProvider(seed.trekId!));
    _around = seed.around;
    // A paused trek takes no new dates, and the form would only say so at the end.
    if (trek != null && trek.status == TrekStatus.live) _pick(trek, around: seed.around);
    // It was meant for this page, and not for the next new batch too.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(batchSeedProvider.notifier).clear();
    });
  }

  DateTime? _around;

  @override
  void dispose() {
    _price.dispose();
    _meeting.dispose();
    _note.dispose();
    super.dispose();
  }

  void _take(BatchDraft draft, {BatchDraft? first}) {
    _first = first ?? draft;
    _draft = draft;
    _kept = null;
    _price.text = draft.priceInr == null
        ? ''
        : const RupeeFormatter()
              .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: '${draft.priceInr}'))
              .text;
    _meeting.text = draft.meetingPoint;
    _note.text = draft.note;
  }

  void _pick(Trek trek, {DateTime? around}) {
    final today = ref.read(todayProvider);
    final week = around ?? _around;
    final fresh = BatchDraft.fresh(
      trek,
      mine: ref.read(myBatchesProvider),
      start: week == null ? null : firstOpenDay(trek, week, today),
    );
    _tried = false;
    final kept = _kept;
    if (kept == null) return _take(fresh);
    if (kept.trek.id == trek.id) return _backToKept();
    _take(
      kept.onto(trek, first: _first!, fresh: fresh, today: today),
      first: fresh,
    );
  }

  void _chooseAgain() => setState(() {
    _kept = _draft;
    _draft = null;
  });

  void _backToKept() {
    _draft = _kept;
    _kept = null;
  }

  /// Why [leader] cannot walk the days that are chosen.
  String? _clashOf(AppUser leader) {
    final draft = _draft, start = _draft?.start;
    if (draft == null || start == null) return null;
    final clash = clashFor(
      leader.id,
      start: start,
      days: draft.days,
      among: ref.read(batchesProvider),
      except: widget.batchId,
    );
    return clash == null
        ? null
        : clashInWords(
            leader,
            clash,
            myId: ref.read(currentUserProvider)?.id,
            trek: ref.read(trekByIdProvider(clash.trekId)),
          );
  }

  Map<BatchField, String> _problems(BatchDraft draft, Departure? d) {
    final leader = ref.read(activeLeaderProvider(draft.leaderId));
    return problemsWith(
      draft,
      today: ref.read(todayProvider),
      booked: d?.heads ?? 0,
      was: d?.batch.start,
      leaderClash: leader == null ? null : _clashOf(leader),
    );
  }

  void _submit(Departure? d) {
    final draft = _draft;
    if (draft == null) return;
    final problems = _problems(draft, d);
    if (problems.isNotEmpty) {
      setState(() => _tried = true);
      Haptics.land();
      _show(problems.keys.first);
      return;
    }
    d == null ? _open(draft) : _save(draft, d);
  }

  void _show(BatchField field) {
    final part = _parts[field]?.currentContext;
    if (part == null) return;
    glideIntoView(part, alignment: .08);
  }

  void _open(BatchDraft draft) {
    final store = ref.read(batchesProvider.notifier);
    final batch = attempt(
      context,
      () => store.create(
        trekId: draft.trek.id,
        start: draft.start!,
        days: draft.days,
        capacity: draft.capacity,
        offlineSeats: draft.outside,
        priceInr: draft.priceInr!,
        meetingPoint: draft.meetingPoint,
        reportAt: draft.reportAt,
        note: draft.note,
        leaderId: draft.leaderId,
      ),
    );
    if (batch == null) return;
    final what = '${draft.trek.name}, ${Format.range(batch.start, batch.end)},';
    _leave(
      batch,
      batch.offlineSeats >= batch.capacity
          ? '$what is open, and full already.'
          : ref.read(bookingOpenProvider)
          ? '$what can be booked now.'
          : '$what is open. People can book it once an admin opens booking again.',
    );
  }

  Future<void> _save(BatchDraft draft, Departure d) async {
    final store = ref.read(batchesProvider.notifier);
    final after = draft.asBatch(d.batch.start);
    final otherDays = !after.hasDaysOf(d.batch);
    final otherPlace =
        draft.reportAt != d.batch.reportAt || draft.meetingPoint.trim() != d.batch.meetingPoint;
    var reason = '';
    if (otherDays && d.sold > 0) {
      final answer = await askToMove(context, d, to: after);
      if (answer == null || !mounted) return;
      reason = answer;
    }
    final saved = attemptDo(
      context,
      () => store.update(
        d.batch.id,
        start: draft.start,
        days: draft.days,
        capacity: draft.capacity,
        offlineSeats: draft.outside,
        priceInr: draft.priceInr,
        meetingPoint: draft.meetingPoint,
        reportAt: draft.reportAt,
        note: draft.note,
        leaderId: () => draft.leaderId,
        reason: reason,
      ),
    );
    if (!saved) return;
    _leave(
      after,
      (otherDays || otherPlace) && d.heads > 0
          ? 'Saved. ${Format.plural(d.heads, 'person knows', 'people know')} the new '
                '${otherDays ? 'days' : 'plan'}.'
          : 'Saved.',
    );
  }

  void _leave(Batch batch, String words) {
    Haptics.land();
    setState(() => _done = true);
    ref.read(boardFocusProvider.notifier).show(batch.start);
    showToast(context, words, icon: Icons.check_rounded);
    context.canPop() ? context.pop() : context.go(Routes.batches);
  }

  /// Asks before work is thrown away.
  Future<void> _askToLeave() async {
    final leave = await showTrailSheet<bool>(
      context,
      title: 'Leave without saving?',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What you changed here will be lost.', style: Type.body.soft(sheet)),
          const SizedBox(height: 20),
          SunButton(label: 'Keep editing', onPressed: () => Navigator.of(sheet).pop(false)),
          const SizedBox(height: 10),
          QuietButton(
            label: 'Leave without saving',
            expand: true,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    setState(() => _done = true);
    context.canPop() ? context.pop() : context.go(Routes.batches);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.batchId;
    final d = id == null ? null : ref.watch(departureProvider(id));
    if (id != null &&
        !_done &&
        (d == null || !d.isAhead || d.trek.isClosed || ref.watch(wasWalkedProvider(id)))) {
      return _Shown(departure: d, batchId: id);
    }
    final draft = _draft;
    final dirty = !_done && draft != null && draft != _first;
    // Clashes depend on every batch there is.
    ref.watch(batchesProvider);
    final problems = draft == null ? const <BatchField, String>{} : _problems(draft, d);
    return AsksFirst(
      isUnsaved: dirty || (!_done && _kept != null),
      ask: _askToLeave,
      onBack: _kept == null ? null : () => setState(_backToKept),
      child: TrailPage(
        title: id == null ? 'New batch' : 'Edit batch',
        padding: EdgeInsets.zero,
        bottom: draft == null
            ? (_kept == null || _kept!.trek.isClosed
                  ? null
                  : QuietButton(
                      label: 'Keep ${_kept!.trek.name}',
                      expand: true,
                      onPressed: () => setState(_backToKept),
                    ))
            // The page says why, and there is only one way on.
            : draft.trek.isClosed
            ? SunButton(label: 'Pick another trek', onPressed: _chooseAgain)
            : _Dock(
                draft: draft,
                problem: problems.values.firstOrNull,
                label: id == null ? 'Open this batch' : 'Save changes',
                onPressed: id != null && !dirty ? null : () => _submit(d),
              ),
        children: [
          if (draft == null)
            TrekChoice(onPick: (trek) => setState(() => _pick(trek)))
          else
            Ascend(
              key: ValueKey(draft.trek.id),
              // Or a screen reader gets every line of the form in one breath.
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                child: BatchForm(
                  draft: draft,
                  departure: d,
                  parts: _parts,
                  price: _price,
                  meeting: _meeting,
                  note: _note,
                  clashOf: _clashOf,
                  problems: _tried
                      ? problems
                      : {
                          for (final MapEntry(:key, :value) in problems.entries)
                            // The rest would be nagging before anyone has begun.
                            if (key == BatchField.trek ||
                                key == BatchField.seats ||
                                key == BatchField.leader)
                              key: value,
                        },
                  onChanged: (next) => setState(() => _draft = next),
                  onOtherTrek: id == null ? _chooseAgain : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the batch comes to so far, or what it still lacks, above the button.
class _Dock extends StatelessWidget {
  const _Dock({
    required this.draft,
    required this.problem,
    required this.label,
    required this.onPressed,
  });

  final BatchDraft draft;
  final String? problem;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final start = draft.start, end = draft.end;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            problem ??
                '${draft.trek.name}, ${Format.range(start!, end!)}, '
                    '${Format.plural(draft.capacity, 'seat')}',
            style: problem == null ? Type.smallStrong.ink(context) : Type.small.soft(context),
          ),
        ),
        const SizedBox(height: 9),
        SunButton(label: label, onPressed: onPressed),
      ],
    );
  }
}

/// A batch that can no longer be changed, or is not there at all.
class _Shown extends ConsumerWidget {
  const _Shown({required this.departure, required this.batchId});

  final Departure? departure;
  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = departure;
    return TrailPage(
      title: 'Batch',
      children: [
        if (d == null)
          EmptyState(
            title: 'Not one of your batches',
            message: 'It is gone, or it belongs to another organiser.',
            action: 'See your batches',
            onAction: () => context.go(Routes.batches),
          )
        else
          BatchDetail(batchId, leave: (next) => next(context)),
      ],
    );
  }
}
