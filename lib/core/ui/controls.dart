import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../theme/palette.dart';
import '../theme/space.dart';
import '../theme/type.dart';
import 'snug_text.dart';

/// The main action on a screen. One per screen.
class SunButton extends StatelessWidget {
  const SunButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.danger = false,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool danger;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final on = onPressed != null && !busy;
    final bg = danger ? c.danger : c.sun;
    final fg = danger ? (c.night ? c.ground : Colors.white) : c.onSun;
    return Pressable(
      onTap: on ? onPressed : null,
      label: busy ? '$label, working' : label,
      focusRadius: Corners.controlAll,
      child: AnimatedContainer(
        duration: Motion.base,
        constraints: const BoxConstraints(minHeight: 54),
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          color: on || busy ? bg : c.sunken,
          borderRadius: Corners.controlAll,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
              )
            else ...[
              if (icon != null) ...[
                Icon(icon, size: 21, color: on ? fg : c.inkSoft),
                const SizedBox(width: 9),
              ],
              Flexible(
                child: SnugText(
                  label,
                  lines: null,
                  // Switched off it often says what is still missing, so it has
                  // to be as easy to read as anything else.
                  style: Type.label.copyWith(fontSize: 16, color: on ? fg : c.inkSoft),
                  align: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Everything that is not the main action.
class QuietButton extends StatelessWidget {
  const QuietButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final fg = onPressed == null ? c.inkSoft : (danger ? c.danger : c.ink);
    return Pressable(
      onTap: onPressed,
      label: label,
      focusRadius: Corners.controlAll,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: danger ? c.dangerWash : c.sunken,
          borderRadius: Corners.controlAll,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 8)],
            Flexible(
              child: SnugText(
                label,
                lines: null,
                style: Type.label.copyWith(color: fg),
                align: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round icon button, at least 46 across. Always give it a [label].
class RoundAction extends StatelessWidget {
  const RoundAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.onScene = false,
    this.active = false,
    this.badge = 0,
    this.size = 46,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Set when it floats over a diorama rather than the page.
  final bool onScene;
  final bool active;
  final int badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final bg = active ? c.sun : (onScene ? const Color(0x66101B24) : c.sunken);
    final fg = active ? c.onSun : (onScene ? Colors.white : c.ink);
    return Pressable(
      onTap: onPressed,
      depth: .08,
      label: badge > 0 ? '$label, $badge new' : label,
      focusRadius: BorderRadius.circular(size / 2),
      // Inside the button, or a screen reader finds a second, nameless one
      // around it.
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: Motion.base,
              width: size,
              height: size,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: AnimatedSwitcher(
                duration: Motion.base,
                transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                child: Icon(icon, key: ValueKey(icon), size: size * .48, color: fg),
              ),
            ),
            if (badge > 0)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: c.danger,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge > 99 ? '99' : '$badge',
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: Type.caption.copyWith(
                      color: c.night ? c.ground : Colors.white,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A filter or option that stays picked.
class PickChip extends StatelessWidget {
  const PickChip({
    required this.label,
    required this.picked,
    required this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final bool picked;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .05,
      selected: picked,
      focusRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.ascend,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: picked ? c.ink : c.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: picked ? c.ink : c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: picked ? c.sun : c.inkSoft),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: SnugText(
                label,
                lines: null,
                style: Type.smallStrong.copyWith(color: picked ? c.surface : c.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum Tone { plain, sun, good, warn, danger, info }

extension ToneColors on Tone {
  (Color, Color) of(Palette c) => switch (this) {
    Tone.plain => (c.sunken, c.inkSoft),
    Tone.sun => (c.sunWash, c.sunInk),
    Tone.good => (c.goodWash, c.good),
    Tone.warn => (c.warnWash, c.warn),
    Tone.danger => (c.dangerWash, c.danger),
    Tone.info => (c.infoWash, c.info),
  };
}

/// A short status word. Add an icon when the meaning matters, so it never
/// rests on colour alone.
class Tag extends StatelessWidget {
  const Tag(this.label, {this.tone = Tone.plain, this.icon, super.key});

  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tone.of(context.palette);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: Corners.tagAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
          Flexible(
            child: Text(label, style: Type.caption.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// Two to four mutually exclusive views, with a plate that slides between them.
///
/// Where a word does not fit in its share of the width, because the letters are
/// large or the phone is narrow, they become chips that wrap.
class Segments<T> extends StatelessWidget {
  const Segments({required this.options, required this.value, required this.onChanged, super.key});

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// What the track keeps around its words, and each word around itself.
  static const _edge = 4.0, _room = 6.0;

  void _pick(T option) {
    if (option != value) onChanged(option);
  }

  bool _fit(BuildContext context, double width) {
    final share = (width - 2 * _edge) / options.length - 2 * _room;
    final style = DefaultTextStyle.of(context).style.merge(Type.smallStrong);
    return options.values.every((label) {
      final words = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = words.width <= share;
      words.dispose();
      return fits;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => _fit(context, box.maxWidth) ? _track(context) : _chips(),
  );

  Widget _chips() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final MapEntry(:key, value: label) in options.entries)
        PickChip(label: label, picked: key == value, onTap: () => _pick(key)),
    ],
  );

  Widget _track(BuildContext context) {
    final c = context.palette;
    final keys = options.keys.toList();
    final at = keys.indexOf(value).clamp(0, keys.length - 1);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: _edge),
      decoration: BoxDecoration(color: c.sunken, borderRadius: Corners.controlAll),
      child: Stack(
        children: [
          Positioned.fill(
            top: 4,
            bottom: 4,
            child: AnimatedAlign(
              duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
              curve: Motion.ascend,
              alignment: Alignment(keys.length == 1 ? 0 : -1 + 2 * at / (keys.length - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / keys.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    // Raised means lighter, by night as well.
                    color: c.night ? const Color(0xFF3A4F5D) : c.surface,
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final k in keys)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k == value,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (k != value) Haptics.tick();
                        _pick(k);
                      },
                      child: Padding(
                        // The plate is smaller than what the finger may hit.
                        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: _room),
                        child: Text(
                          options[k]!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Type.smallStrong.copyWith(color: k == value ? c.ink : c.inkSoft),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A labelled text input. The label stays put above the field.
class Entry extends StatelessWidget {
  const Entry({
    required this.label,
    this.controller,
    this.hint,
    this.help,
    this.error,
    this.initial,
    this.keyboard,
    this.onChanged,
    this.onSubmitted,
    this.lines = 1,
    this.prefix,
    this.suffix,
    this.button,
    this.formatters,
    this.autofill,
    this.action,
    this.focusNode,
    this.autofocus = false,
    this.maxLength,
    this.roomBelow,
    super.key,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? help;
  final String? error;
  final String? initial;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int lines;
  final String? prefix;

  /// Words or a sign at the end of the field, such as a unit.
  final Widget? suffix;

  /// A round button at the end of the field, in place of [suffix]. The field does
  /// not count letters then: that would stand below it and push the button down.
  final Widget? button;
  final List<TextInputFormatter>? formatters;
  final Iterable<String>? autofill;
  final TextInputAction? action;
  final FocusNode? focusNode;
  final bool autofocus;
  final int? maxLength;

  /// How much of the page below the line they write on stays in view, for a field
  /// that finds things as they type. Otherwise it is the next few lines.
  final double? roomBelow;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final next = MediaQuery.textScalerOf(context).scale(24) * (lines - 1);
    final wrong = error == null
        ? null
        : OutlineInputBorder(
            borderRadius: Corners.controlAll,
            borderSide: BorderSide(color: c.danger, width: 1.6),
          );
    Widget field = TextFormField(
      controller: controller,
      initialValue: controller == null ? initial : null,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboard,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 4,
      maxLength: maxLength,
      inputFormatters: formatters,
      autofillHints: autofill,
      textInputAction: action,
      textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
      scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, roomBelow ?? 20 + math.min(next, 70)),
      style: Type.body.ink(context),
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: lines,
        counterText: button == null ? null : '',
        // A prefix icon, because prefix text hides until the field is used.
        prefixIcon: prefix == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 16, right: 10),
                child: Text(prefix!, style: Type.body.soft(context)),
              ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: button == null ? suffix : const SizedBox(width: 60),
        enabledBorder: wrong,
        focusedBorder: wrong,
      ),
    );
    if (button case final button?) {
      // Over the field and not inside it. What a field holds stays behind for
      // screen readers when a list scrolls it out of sight.
      field = Stack(
        children: [
          field,
          Positioned(top: 0, right: 5, bottom: 0, child: Center(child: button)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) ...[
          ExcludeSemantics(child: Text(label, style: Type.smallStrong.ink(context))),
          const SizedBox(height: 7),
        ],
        Semantics(label: label.isEmpty ? null : label, child: field),
        if (error ?? help case final note?) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: error != null,
            child: Text(
              note,
              style: Type.small.copyWith(color: error == null ? c.inkSoft : c.danger),
            ),
          ),
        ],
      ],
    );
  }
}

/// Minus, number, plus.
class CountStepper extends StatelessWidget {
  const CountStepper({
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.label = 'Count',
    super.key,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '$value',
    increasedValue: value < max ? '${value + 1}' : null,
    decreasedValue: value > min ? '${value - 1}' : null,
    onIncrease: value < max ? () => onChanged(value + 1) : null,
    onDecrease: value > min ? () => onChanged(value - 1) : null,
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RoundAction(
          icon: Icons.remove_rounded,
          label: 'One less',
          onPressed: value > min ? () => onChanged(value - 1) : null,
          size: 48,
        ),
        SizedBox(
          width: 50,
          child: AnimatedSwitcher(
            duration: Motion.quick,
            transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
            child: Text(
              '$value',
              key: ValueKey(value),
              textAlign: TextAlign.center,
              style: Type.figure(24).ink(context),
            ),
          ),
        ),
        RoundAction(
          icon: Icons.add_rounded,
          label: 'One more',
          onPressed: value < max ? () => onChanged(value + 1) : null,
          size: 48,
        ),
      ],
    ),
  );
}
