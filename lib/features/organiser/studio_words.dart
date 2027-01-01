import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/controls.dart';
import '../../data/store/studio_draft.dart';
import 'studio_parts.dart';

/// What people read: why, what it is like, and what they will meet.
class WordsStep extends StatelessWidget {
  const WordsStep({required this.draft, required this.change, super.key});

  final StudioDraft draft;
  final Change change;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 20),
      Entry(
        label: 'Why go, in one line',
        initial: draft.tagline,
        lines: 2,
        formatters: [LengthLimitingTextInputFormatter(70)],
        onChanged: (v) => change((d) => d.copyWith(tagline: v)),
      ),
      const SizedBox(height: 16),
      Entry(
        label: 'What it is like',
        help: 'Three or four sentences, the way you would tell a friend.',
        initial: draft.story,
        lines: 5,
        onChanged: (v) => change((d) => d.copyWith(story: v)),
      ),
      Ask(
        'What people remember',
        why: 'Up to three things, a few words each.',
        child: Column(
          children: [
            for (var i = 0; i < draft.highlights.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  label: 'Number ${i + 1}',
                  child: Entry(
                    label: '',
                    initial: draft.highlights[i],
                    hint: const [
                      'A camp above the clouds',
                      'The last village with a tea stall',
                      'Ice on the lake until May',
                    ][i % 3],
                    formatters: [LengthLimitingTextInputFormatter(60)],
                    onChanged: (v) =>
                        change((d) => d.copyWith(highlights: [...d.highlights]..[i] = v)),
                  ),
                ),
              ),
          ],
        ),
      ),
      Ask(
        'Who lives there',
        why: 'With commas between the names. Leave out what you are not sure of.',
        top: 18,
        child: Column(
          children: [
            Entry(
              label: 'Trees and flowers',
              initial: draft.flora,
              onChanged: (v) => change((d) => d.copyWith(flora: v)),
            ),
            const SizedBox(height: 16),
            Entry(
              label: 'Animals and birds',
              initial: draft.fauna,
              onChanged: (v) => change((d) => d.copyWith(fauna: v)),
            ),
          ],
        ),
      ),
    ],
  );
}
