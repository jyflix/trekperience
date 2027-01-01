import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/catalog/safety_data.dart';
import 'symptom_check.dart';

/// Takes the two numbers of an oximeter, after saying how to get good ones.
Future<void> askReading(BuildContext context, WidgetRef ref) async {
  final check = ref.read(symptomChecksProvider).first;
  final reading = await showTrailSheet<(int, int)>(
    context,
    title: 'Oximeter reading',
    builder: (_) => _Reading(spo2: check.spo2, pulse: check.pulse),
  );
  if (reading == null) return;
  ref.read(symptomChecksProvider.notifier).measure(spo2: reading.$1, pulse: reading.$2);
}

class _Reading extends StatefulWidget {
  const _Reading({this.spo2, this.pulse});

  final int? spo2, pulse;

  @override
  State<_Reading> createState() => _ReadingState();
}

class _ReadingState extends State<_Reading> {
  late int _spo2 = widget.spo2 ?? 90;
  late int _pulse = widget.pulse ?? 80;

  /// Nothing is written down that nobody has looked at.
  late bool _isSet = widget.spo2 != null;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, step) in Safety.oximeterSteps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 24, child: Text('${i + 1}', style: Type.bodyStrong.ink(context))),
              Expanded(child: Text(step, style: Type.body.ink(context))),
            ],
          ),
        ),
      const SizedBox(height: 12),
      _Dial(
        label: 'Oxygen',
        unit: '%',
        value: _spo2,
        min: 50,
        max: 100,
        onChanged: (v) => setState(() {
          _spo2 = v;
          _isSet = true;
        }),
      ),
      const SizedBox(height: 10),
      _Dial(
        label: 'Pulse',
        unit: 'a minute',
        value: _pulse,
        min: 30,
        max: 200,
        onChanged: (v) => setState(() {
          _pulse = v;
          _isSet = true;
        }),
      ),
      const SizedBox(height: 14),
      Text(Safety.oximeterLimits, style: Type.small.soft(context)),
      const SizedBox(height: 18),
      SunButton(
        label: _isSet ? 'Save the reading' : 'Set both numbers',
        onPressed: _isSet ? () => Navigator.of(context).pop((_spo2, _pulse)) : null,
      ),
    ],
  );
}

/// A number with a slide and two big buttons, for fingers that are cold.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label, unit;
  final int value, min, max;
  final ValueChanged<int> onChanged;

  void _set(int next) {
    if (next < min || next > max || next == value) return;
    Haptics.tick();
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    Widget step(int by, IconData icon, String name) => Pressable(
      onTap: () => _set(value + by),
      depth: .07,
      label: '$name ${label.toLowerCase()}',
      focusRadius: BorderRadius.circular(26),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: c.sunken, shape: BoxShape.circle),
        child: Icon(icon, size: 26, color: c.ink),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Type.heading.ink(context)),
        Row(
          children: [
            step(-1, Icons.remove_rounded, 'Lower'),
            Expanded(
              child: Column(
                children: [
                  FittedBox(
                    child: Text.rich(
                      TextSpan(
                        text: '$value',
                        style: Type.figure(38).ink(context),
                        children: [TextSpan(text: ' $unit', style: Type.body.soft(context))],
                      ),
                    ),
                  ),
                  Slider(
                    value: value.toDouble(),
                    min: min.toDouble(),
                    max: max.toDouble(),
                    label: '$value',
                    semanticFormatterCallback: (v) => '$label ${v.round()} $unit',
                    onChanged: (v) => _set(v.round()),
                  ),
                ],
              ),
            ),
            step(1, Icons.add_rounded, 'Raise'),
          ],
        ),
      ],
    );
  }
}
