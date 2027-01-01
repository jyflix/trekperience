import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../domain/domain.dart';
import 'leader_batches.dart';
import 'scan_desk.dart';

/// Asks for a booking code with keys made for gloves: only the letters a code
/// can have. Gives back a code that exists, or null.
Future<String?> askForCode(BuildContext context) =>
    showTrailSheet<String>(context, title: 'Type the code', builder: (_) => const _CodePad());

class _CodePad extends ConsumerStatefulWidget {
  const _CodePad();

  @override
  ConsumerState<_CodePad> createState() => _CodePadState();
}

class _CodePadState extends ConsumerState<_CodePad> {
  static const _prefix = 'TRK-', _length = 5;

  String _typed = '';
  bool _unknown = false;

  void _add(String letter) {
    if (_typed.length >= _length) return;
    setState(() {
      _typed += letter;
      _unknown = false;
    });
    if (_typed.length == _length) _try('$_prefix$_typed');
  }

  void _remove() => setState(() {
    _typed = _typed.substring(0, math.max(0, _typed.length - 1));
    _unknown = false;
  });

  void _try(String code) {
    if (ref.read(scanDeskProvider).find(code) == null) {
      Haptics.strike();
      setState(() => _unknown = true);
      return;
    }
    Navigator.of(context).pop(code);
  }

  /// The bookings they still wait for whose code starts like this.
  List<Booking> get _possible {
    final today = ref.watch(scannedBatchProvider);
    return [
      if (today != null)
        for (final booking in ref.watch(batchBookingsProvider(today.id)))
          if (!booking.isCancelled &&
              !booking.everyoneIn &&
              booking.code.startsWith('$_prefix$_typed'))
            booking,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final possible = _typed.length == _length ? const <Booking>[] : _possible;
    final guess = _typed.isNotEmpty && possible.length == 1 ? possible.single : null;
    final likely = {for (final booking in possible) booking.code[_prefix.length + _typed.length]};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Code $_prefix$_typed',
          liveRegion: true,
          excludeSemantics: true,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: Row(
              children: [
                Text('TRK', style: Type.figure(30).copyWith(color: c.inkSoft)),
                const SizedBox(width: 12),
                for (var i = 0; i < _length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Container(
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.sunken,
                        borderRadius: Corners.controlAll,
                        border: i == _typed.length ? Border.all(color: c.ink, width: 2) : null,
                      ),
                      child: Text(
                        i < _typed.length ? _typed[i] : '',
                        style: Type.figure(32).copyWith(color: _unknown ? c.danger : c.ink),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Always as tall as its largest state, or the keys would jump under the
        // finger.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: guess == null
              ? Text(
                  _unknown
                      ? 'Nobody has $_prefix$_typed. Look at each letter again. A code never has an '
                            'I, an O, a 0 or a 1.'
                      : likely.isEmpty
                      ? 'It stands under the QR on their pass.'
                      : 'It stands under the QR on their pass. The green keys lead to people you '
                            'still wait for.',
                  style: Type.small.copyWith(color: _unknown ? c.danger : c.inkSoft),
                )
              : Pressable(
                  onTap: () => _try(guess.code),
                  label: 'Use ${guess.code}, ${guess.leadName}',
                  focusRadius: Corners.controlAll,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: c.goodWash, borderRadius: Corners.controlAll),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${guess.leadName}, ${Format.plural(guess.heads, 'person', 'people')}',
                            style: Type.bodyStrong.copyWith(color: c.good),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, color: c.good),
                      ],
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 6.0;
            final columns = ((box.maxWidth + gap) / (50 + gap)).floor().clamp(5, 11);
            final width = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final letter in Booking.codeAlphabet.split(''))
                  _Key(
                    width: width,
                    label: letter,
                    color: likely.contains(letter) ? c.goodWash : c.sunken,
                    onTap: () => _add(letter),
                    child: Text(
                      letter,
                      style: Type.figure(24)
                          .copyWith(color: likely.contains(letter) ? c.good : c.ink),
                    ),
                  ),
                // Takes what is left of the last row, so it is easy to hit.
                _Key(
                  width: box.maxWidth - Booking.codeAlphabet.length % columns * (width + gap),
                  label: 'Delete the last letter',
                  color: c.sunken,
                  onTap: _typed.isEmpty ? null : _remove,
                  child: Icon(
                    Icons.backspace_outlined,
                    size: 22,
                    color: _typed.isEmpty ? c.inkFaint : c.ink,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.width,
    required this.label,
    required this.color,
    required this.onTap,
    required this.child,
  });

  final double width;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    depth: .07,
    label: label,
    focusRadius: Corners.controlAll,
    child: AnimatedContainer(
      duration: Motion.quick,
      width: width,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: Corners.controlAll),
      child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child),
    ),
  );
}
