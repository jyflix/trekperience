import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import 'gear_glyph.dart';
import 'gear_look.dart';
import 'packing_plan.dart';
import 'tick_mark.dart';

/// One thing to pack. Tap it, or hold it and carry it to the bag.
class PackRow extends StatefulWidget {
  const PackRow({
    required this.item,
    required this.look,
    required this.packed,
    required this.onToggle,
    required this.onLetGo,
    this.rented = false,
    this.onRemove,
    super.key,
  });

  final PackItem item;
  final GearLook look;
  final bool packed;

  /// It comes with the booking, so nobody has to buy or find it.
  final bool rented;

  /// Called with where the drawing is on screen.
  final void Function(Rect glyph) onToggle;

  /// Let go somewhere other than over the bag. Flies it home from [from] to
  /// [glyph] and calls [landed] when it is back.
  final void Function(Rect from, Rect glyph, VoidCallback landed) onLetGo;

  /// For things people added themselves.
  final VoidCallback? onRemove;

  @override
  State<PackRow> createState() => _PackRowState();
}

class _PackRowState extends State<PackRow> {
  final _glyph = GlobalKey();

  /// In someone's hand, or on its way back.
  bool _lifted = false;

  static const _lift = 72.0;

  Rect get _glyphRect {
    final box = _glyph.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : Rect.zero;
  }

  void _letGo(Offset at) => widget.onLetGo(
    Rect.fromCenter(center: at - const Offset(0, _lift * .6), width: _lift, height: _lift),
    _glyphRect,
    () {
      if (mounted) setState(() => _lifted = false);
    },
  );

  @override
  Widget build(BuildContext context) {
    final item = widget.item, packed = widget.packed;
    return LongPressDraggable<PackItem>(
      data: item,
      maxSimultaneousDrags: packed ? 0 : 1,
      delay: const Duration(milliseconds: 220),
      hapticFeedbackOnStart: false,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: () {
        Haptics.tap();
        setState(() => _lifted = true);
      },
      onDragCompleted: () => setState(() => _lifted = false),
      onDraggableCanceled: (_, at) => _letGo(at),
      feedback: FractionalTranslation(
        translation: const Offset(-.5, -1.1),
        child: GearGlyph(widget.look, size: _lift),
      ),
      child: MergeSemantics(
        child: Semantics(
          checked: packed,
          customSemanticsActions: {
            CustomSemanticsAction(label: 'Take ${item.name} off the list'): ?widget.onRemove,
          },
          child: Pressable(
            onTap: () => widget.onToggle(_glyphRect),
            depth: .012,
            label: _spoken,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: Motion.settle,
                    curve: Motion.ascend,
                    width: 50,
                    height: packed ? 38 : 50,
                    alignment: Alignment.center,
                    child: FittedBox(
                      child: GearGlyph(widget.look, key: _glyph, gone: packed || _lifted),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _Words(item, packed: packed, rented: widget.rented),
                  ),
                  const SizedBox(width: 12),
                  if (widget.onRemove case final remove?)
                    // The row reads as one thing, so a screen reader finds this
                    // among its actions.
                    ExcludeSemantics(
                      child: RoundAction(
                        icon: Icons.close_rounded,
                        label: 'Take ${item.name} off the list',
                        onPressed: remove,
                      ),
                    ),
                  if (widget.onRemove != null) const SizedBox(width: 8),
                  TickMark(packed),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _spoken => [
    widget.item.name,
    if (widget.item.essential) 'essential',
    if (widget.item.grams case final grams?) weightOf(grams),
    if (widget.item.worn) 'worn, not carried',
    if (widget.rented) 'rented with your trip',
    if (!widget.packed && widget.item.why.isNotEmpty) widget.item.why,
  ].join(', ');
}

class _Words extends StatelessWidget {
  const _Words(this.item, {required this.packed, required this.rented});

  final PackItem item;
  final bool packed, rented;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final facts = [
      if (item.grams case final grams?) item.worn ? '${weightOf(grams)}, worn' : weightOf(grams),
      if (item.isOwn) 'Your own, not weighed',
      if (!rented)
        if (item.rentPerDayInr case final rent?) 'rent for ${Format.inr(rent)} a day',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedDefaultTextStyle(
          duration: Motion.base,
          style: Type.bodyStrong
              .vary(weight: packed ? 480 : 620)
              .copyWith(color: packed ? c.inkSoft : c.ink, height: 1.25),
          child: Text(item.name),
        ),
        // The reason has done its work once the thing is packed.
        Grow(
          duration: Motion.settle,
          alignment: Alignment.topLeft,
          child: packed || item.why.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(item.why, style: Type.small.soft(context)),
                  ),
                ),
        ),
        if (!packed)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text.rich(
              TextSpan(
                style: Type.caption.soft(context),
                children: [
                  if (item.essential)
                    TextSpan(text: 'Essential', style: Type.caption.vary(weight: 700).ink(context)),
                  if (item.essential && facts.isNotEmpty) const TextSpan(text: '  ·  '),
                  TextSpan(text: facts.join('  ·  ')),
                  if (rented)
                    TextSpan(
                      text:
                          '${facts.isEmpty && !item.essential ? '' : '  ·  '}rented with your trip',
                      style: Type.caption.vary(weight: 700).tint(c.good),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
