import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';

/// Asks what there is to remember about this spot. One tap is enough; words of
/// their own are there for warm hands.
Future<String?> askMark(BuildContext context) =>
    showTrailSheet<String>(context, title: 'What is here?', builder: (_) => const _Marks());

class _Marks extends StatefulWidget {
  const _Marks();

  @override
  State<_Marks> createState() => _MarksState();
}

class _MarksState extends State<_Marks> {
  final _own = TextEditingController();

  static const _usual = [
    ('Water', Icons.water_drop_outlined),
    ('Turn-off', Icons.fork_right_rounded),
    ('Resting place', Icons.chair_outlined),
    ('View', Icons.visibility_outlined),
    ('Slippery', Icons.warning_amber_rounded),
    ('Phone signal', Icons.signal_cellular_alt_rounded),
  ];

  void _save([String? label]) {
    final text = (label ?? _own.text).trim();
    if (text.isNotEmpty) Navigator.of(context).pop(text);
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            const gap = 10.0;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (label, icon) in _usual)
                  SizedBox(
                    width: (box.maxWidth - gap) / 2,
                    child: Pressable(
                      onTap: () => _save(label),
                      label: label,
                      focusRadius: Corners.controlAll,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 62),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: c.sunken,
                          borderRadius: Corners.controlAll,
                        ),
                        child: Row(
                          children: [
                            Icon(icon, size: 24, color: c.ink),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SnugText(label, lines: null, style: Type.label.ink(context)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Entry(
          label: 'Or in your own words',
          controller: _own,
          maxLength: 40,
          action: TextInputAction.done,
          onSubmitted: _save,
        ),
        const SizedBox(height: 14),
        ListenableBuilder(
          listenable: _own,
          builder: (_, _) => SunButton(
            label: 'Mark this spot',
            onPressed: _own.text.trim().isEmpty ? null : _save,
          ),
        ),
      ],
    );
  }
}
