import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/controls.dart';
import '../../core/ui/pick_day.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/studio_draft.dart';
import 'studio_parts.dart';

/// The sources of a listing and the day they were checked. Only the organiser
/// knows either, so neither is filled in for them.
class FactsAsked extends ConsumerWidget {
  const FactsAsked({required this.draft, required this.change, super.key});

  final StudioDraft draft;
  final Change change;

  Future<void> _pick(BuildContext context, DateTime today) async {
    final day = await pickDay(
      context,
      question: 'When did you check these facts?',
      // Heights last, but rules and water do not.
      from: DateTime(today.year - 2, today.month, today.day),
      until: today,
      today: today,
      picked: switch (draft.checkedOn) {
        final day? when day.isAfter(DateTime(today.year - 2, today.month, today.day)) => day,
        _ => null,
      },
    );
    if (day != null) change((d) => d.copyWith(checkedOn: () => day));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final day = draft.checkedOn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Where do these facts come from?',
          child: Entry(
            label: '',
            hint: 'The page of the forest office, or the day you walked it.',
            help: 'One to a line.',
            initial: draft.sources,
            lines: 3,
            onChanged: (v) => change((d) => d.copyWith(sources: v)),
          ),
        ),
        const SizedBox(height: 14),
        QuietButton(
          label: day == null
              ? 'Pick the day you checked them'
              : 'I checked this on ${Format.date(day)}',
          icon: Icons.event_available_outlined,
          expand: true,
          onPressed: () => _pick(context, today),
        ),
      ],
    );
  }
}
