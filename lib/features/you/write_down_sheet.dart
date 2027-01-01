import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/open_route.dart';
import '../../common/trek_picker.dart';
import '../../common/units.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/journal.dart';
import '../../domain/domain.dart';
import 'turned_back.dart';

/// Writes down a trek from before the app: which one, when, how far, and what
/// there is to remember.
Future<void> writeDownTrek(BuildContext context) async {
  final trek = await pickTrek(context, title: 'Which trek did you walk?');
  if (trek == null || !context.mounted) return;
  final log = await showTrailSheet<TrekLog>(
    context,
    title: trek.name,
    builder: (_) => _WriteDown(trek: trek),
  );
  if (log == null || !context.mounted) return;
  final above = aboveThePages(context);
  log.finished
      ? showToast(
          context,
          'In your journal. There is a stamp waiting too.',
          icon: Icons.approval_rounded,
          action: 'Passport',
          onAction: () => above.push(Routes.passport),
        )
      : showToast(context, 'In your journal.', icon: Icons.check_rounded);
}

class _WriteDown extends ConsumerStatefulWidget {
  const _WriteDown({required this.trek});

  final Trek trek;

  @override
  ConsumerState<_WriteDown> createState() => _WriteDownState();
}

class _WriteDownState extends ConsumerState<_WriteDown> {
  final _notes = TextEditingController();
  DateTime? _start;
  bool _finished = true;
  Waypoint? _turnedAt;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  /// Places before the high point. Whoever got that far finished.
  List<Waypoint> get _places {
    final all = widget.trek.waypoints;
    final top = all.reduce((a, b) => b.altitudeM > a.altitudeM ? b : a);
    final before = [
      for (final place in all)
        if (place.km > 0 && place.km < top.km) place,
    ];
    return before.isNotEmpty ? before : all.skip(1).take(all.length - 2).toList();
  }

  bool get _isReady => _start != null && (_finished || _turnedAt != null);

  Future<void> _pickDay() async {
    final today = ref.read(todayProvider);
    final day = await showDatePicker(
      context: context,
      initialDate: _start ?? today,
      firstDate: DateTime(1970),
      lastDate: today,
      currentDate: today,
      helpText: 'When did you start?',
    );
    if (day != null && mounted) setState(() => _start = day);
  }

  void _save() {
    final now = ref.read(clockProvider)();
    final morning = DateTime(_start!.year, _start!.month, _start!.day, 7);
    final part = _finished ? null : turnedBackAt(widget.trek, _turnedAt!);
    final log = attempt(
      context,
      () => ref
          .read(journalProvider.notifier)
          .add(
            trekId: widget.trek.id,
            startedAt: morning.isAfter(now) ? now : morning,
            finished: _finished,
            notes: _notes.text,
            distanceKm: part?.distanceKm,
            ascentM: part?.ascentM,
            maxAltitudeM: part?.maxAltitudeM,
            duration: part?.duration ?? widget.trek.hoursOnFoot,
          ),
    );
    if (log == null) return;
    Haptics.land();
    Navigator.pop(context, log);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _DayField(day: _start, onTap: _pickDay),
      const SizedBox(height: 18),
      Segments<bool>(
        options: const {true: 'Finished it', false: 'Turned back'},
        value: _finished,
        onChanged: (finished) => setState(() => _finished = finished),
      ),
      Grow(
        child: _finished
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Where did you turn back?', style: Type.label.ink(context)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final place in _places)
                          PickChip(
                            label: '${place.name}, ${ref.altitude(place.altitudeM)}',
                            picked: place == _turnedAt,
                            onTap: () => setState(() => _turnedAt = place),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
      const SizedBox(height: 20),
      Entry(
        label: 'Notes',
        controller: _notes,
        hint: 'Who came along, what you still remember',
        lines: 4,
      ),
      const SizedBox(height: 14),
      Text(
        'This fills your passport. XP is only for treks the app was there for.',
        style: Type.small.soft(context),
      ),
      const SizedBox(height: 18),
      SunButton(label: 'Add to journal', onPressed: _isReady ? _save : null),
    ],
  );
}

/// Looks like the other fields, but opens the calendar.
class _DayField extends StatelessWidget {
  const _DayField({required this.day, required this.onTap});

  final DateTime? day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('First day', style: Type.label.ink(context)),
      const SizedBox(height: 8),
      Pressable(
        onTap: onTap,
        depth: .01,
        focusRadius: Corners.controlAll,
        label: 'First day, ${day == null ? 'not chosen' : Format.date(day!)}',
        child: InputDecorator(
          decoration: const InputDecoration(suffixIcon: Icon(Icons.event_rounded)),
          child: Text(
            day == null ? 'As well as you remember' : Format.date(day!),
            style: day == null ? Type.body.faint(context) : Type.body.ink(context),
          ),
        ),
      ),
    ],
  );
}
