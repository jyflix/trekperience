import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/domain.dart';
import 'call_board.dart';

/// A number that calls when it is tapped and is copied when it is held.
class CallNumber extends StatelessWidget {
  const CallNumber({
    required this.number,
    required this.name,
    required this.child,
    this.radius = Corners.controlAll,
    super.key,
  });

  final String number;

  /// Who answers.
  final String name;
  final Widget child;
  final BorderRadius radius;

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: number));
    Haptics.land();
    showToast(context, 'Copied $number', icon: Icons.copy_rounded);
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Copy the number'): () => _copy(context),
      },
      child: Pressable(
        onTap: () => Outside.call(context, number),
        onLongPress: () => _copy(context),
        depth: .02,
        label: 'Call $name on $number',
        focusRadius: radius,
        child: child,
      ),
    ),
  );
}

/// Ambulance, police and fire side by side, each as large as a thumb in a
/// glove. They stand under one another when the letters are large.
class QuickCalls extends StatelessWidget {
  const QuickCalls(this.lines, {super.key});

  final List<Helpline> lines;

  static const _icons = {
    'Ambulance': Icons.medical_services_outlined,
    'Police': Icons.local_police_outlined,
    'Fire': Icons.local_fire_department_outlined,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth / (MediaQuery.textScalerOf(context).scale(10) / 10) > 270;
      final plates = [for (final line in lines) _plate(context, line, wide: wide)];
      return wide
          ? Row(
              children: [
                for (final (i, plate) in plates.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: plate),
                ],
              ],
            )
          : Column(
              children: [
                for (final (i, plate) in plates.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  plate,
                ],
              ],
            );
    },
  );

  Widget _plate(BuildContext context, Helpline line, {required bool wide}) {
    final c = context.palette;
    final icon = Icon(_icons[line.name] ?? Icons.call_rounded, size: 24, color: c.inkSoft);
    final number = Text(line.number, style: Type.figure(40, weight: 700).copyWith(color: c.ink));
    final style = Type.smallStrong.ink(context);
    return CallNumber(
      number: line.number,
      name: line.name,
      radius: Corners.cardAll,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
        decoration: BoxDecoration(color: c.surface, borderRadius: Corners.cardAll),
        child: wide
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  icon,
                  const SizedBox(height: 14),
                  FittedBox(child: number),
                  const SizedBox(height: 7),
                  FittedBox(child: Text(line.name, style: style)),
                ],
              )
            : Row(
                children: [
                  icon,
                  const SizedBox(width: 12),
                  Expanded(child: SnugText(line.name, style: style)),
                  const SizedBox(width: 10),
                  number,
                ],
              ),
      ),
    );
  }
}

/// Who answers, what for and when, then every number they have as a button
/// of its own.
class CallLine extends StatelessWidget {
  const CallLine(this.line, {super.key});

  final Helpline line;

  @override
  Widget build(BuildContext context) {
    final about = [
      if (line.detail.isNotEmpty) line.detail,
      if (hoursOf(line) case final hours?) '$hours.',
    ].join(' ');
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            line.name,
            style: Type.bodyStrong.copyWith(color: context.palette.ink, height: 1.25),
          ),
          const SizedBox(height: 3),
          Text(about, style: Type.small.soft(context)),
          const SizedBox(height: 2),
          for (final number in line.numbers) _NumberRow(number: number, name: line.name),
        ],
      ),
    );
  }
}

class _NumberRow extends StatelessWidget {
  const _NumberRow({required this.number, required this.name});

  final String number;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return CallNumber(
      number: number,
      name: name,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(number, style: Type.figure(28).copyWith(color: c.ink)),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
              child: Icon(Icons.call_rounded, size: 23, color: c.ground),
            ),
          ],
        ),
      ),
    );
  }
}
