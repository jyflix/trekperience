import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/snug_text.dart';
import 'check_draft.dart';

/// Four symptoms across, four answers each. One look shows what has been asked.
class SymptomGrid extends StatelessWidget {
  const SymptomGrid({required this.answers, required this.onChanged, super.key});

  final Map<Symptom, int> answers;

  /// Gets what was answered just now. Null shows answers that have been saved.
  final ValueChanged<Map<Symptom, int>>? onChanged;

  static const _gap = 7.0;

  void _answer(Symptom symptom, int level) {
    Haptics.tick();
    onChanged!({symptom: level});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return LayoutBuilder(
      builder: (context, box) {
        // With large letters the names stand above their answers.
        final isWide = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) > 300;
        final names = isWide ? 84.0 : 0.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Row(
                  children: [
                    SizedBox(width: names),
                    for (final (i, word) in howBad.indexed) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      Expanded(
                        child: SnugText(
                          word,
                          align: TextAlign.center,
                          style: Type.caption.soft(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (final symptom in Symptom.values) ...[
              if (!isWide)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  child: Text(symptom.label, style: Type.bodyStrong.ink(context)),
                ),
              Row(
                children: [
                  if (isWide)
                    SizedBox(
                      width: names,
                      child: Text(symptom.label, style: Type.bodyStrong.ink(context)),
                    ),
                  for (var level = 0; level < howBad.length; level++) ...[
                    if (level > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: _Answer(
                        level: level,
                        picked: answers[symptom] == level,
                        label: '${symptom.label}, ${howBad[level].toLowerCase()}',
                        onTap: onChanged == null ? null : () => _answer(symptom, level),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: _gap),
            ],
            if (onChanged != null) ...[
              const SizedBox(height: 3),
              Pressable(
                onTap: () {
                  Haptics.land();
                  onChanged!({for (final symptom in Symptom.values) symptom: 0});
                },
                label: 'No to all four',
                focusRadius: Corners.controlAll,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 54),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: Corners.controlAll,
                    border: Border.all(color: c.line, width: 1.5),
                  ),
                  child: Text('No to all four', style: Type.label.ink(context)),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({
    required this.level,
    required this.picked,
    required this.label,
    required this.onTap,
  });

  final int level;
  final bool picked;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final fill = switch ((picked, level)) {
      (false, _) => c.sunken,
      (true, 0) => c.good,
      (true, 3) => c.danger,
      (true, _) => c.warn,
    };
    return Pressable(
      onTap: onTap,
      depth: .07,
      label: label,
      selected: picked,
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.quick,
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fill, borderRadius: Corners.controlAll),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Text(
            '$level',
            style: Type.figure(
              24,
              weight: picked ? 720 : 560,
            ).copyWith(color: picked ? c.ground : c.inkSoft),
          ),
        ),
      ),
    );
  }
}
