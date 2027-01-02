import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/motion/second_tap.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../data/live/live_trek.dart';
import 'mark_sheet.dart';

/// The plate and what is written on it: ink on a bright day, and never a white
/// slab in front of eyes that are used to the night.
({Color fill, Color text}) _plateOf(BuildContext context) {
  final c = context.palette;
  return c.night ? (fill: c.sunken, text: c.ink) : (fill: c.ink, text: c.surface);
}

/// What a walker needs without looking for it, on a dark plate just above the
/// tabs: drink, mark, pause. In a pause it holds going on and finishing.
class WalkControls extends ConsumerStatefulWidget {
  const WalkControls({required this.onFinish, super.key});

  /// Asks how it went and ends the walk.
  final VoidCallback onFinish;

  static const double height = 78;

  @override
  ConsumerState<WalkControls> createState() => _WalkControlsState();
}

class _WalkControlsState extends ConsumerState<WalkControls> {
  /// Waiting for the phone to say whether the GPS works again.
  bool _asking = false;

  LiveTrekController get _walk => ref.read(liveTrekProvider.notifier);

  Future<void> _goOn() async {
    if (_asking) return;
    setState(() => _asking = true);
    final on = await _walk.resume();
    if (!mounted) return;
    setState(() => _asking = false);
    if (on) Haptics.land();
  }

  void _drink() {
    _walk.drink(_sip);
    Haptics.tap();
  }

  Future<void> _mark() async {
    final label = await askMark(context);
    if (label == null || !mounted) return;
    _walk.mark(label);
    Haptics.land();
  }

  static const _sip = 250;

  @override
  Widget build(BuildContext context) {
    final phase = ref.watch(myLiveTrekProvider.select((l) => l.phase));
    final Widget inside = switch (phase) {
      LivePhase.running => Row(
        key: const ValueKey('running'),
        children: [
          Expanded(child: _Drink(onTap: _drink)),
          Expanded(child: _Mark(onTap: _mark)),
          Expanded(
            child: _PlateButton(
              label: 'Pause',
              icon: const Icon(Icons.pause_rounded, size: 32),
              onTap: () {
                _walk.pause();
                Haptics.land();
              },
            ),
          ),
        ],
      ),
      LivePhase.paused || LivePhase.idle => Row(
        key: const ValueKey('paused'),
        children: [
          Expanded(child: HoldToFinish(onHeld: widget.onFinish)),
          Expanded(
            child: _PlateButton(
              label: _asking ? 'Looking for GPS' : 'Go on',
              icon: const Icon(Icons.play_arrow_rounded, size: 34),
              main: true,
              onTap: _asking ? null : _goOn,
            ),
          ),
        ],
      ),
      LivePhase.arrived => _PlateButton(
        key: const ValueKey('arrived'),
        label: 'Plant the flag',
        icon: const Icon(Icons.flag_rounded, size: 30),
        main: true,
        onTap: widget.onFinish,
      ),
    };
    return Container(
      height: WalkControls.height,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _plateOf(context).fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: AnimatedSwitcher(
          duration: Motion.base,
          switchInCurve: Motion.ascend,
          transitionBuilder: plainFade,
          child: inside,
        ),
      ),
    );
  }
}

/// One part of the plate: a mark and a word, as big as a thumb in a glove.
class _PlateButton extends StatelessWidget {
  const _PlateButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.main = false,
    super.key,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onTap;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ink = main ? c.onSun : _plateOf(context).text;
    return Pressable(
      onTap: onTap,
      depth: .05,
      label: label,
      focusRadius: BorderRadius.circular(15),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: main ? c.sun : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: IconTheme(
          data: IconThemeData(color: ink),
          child: Center(
            child: Flex(
              direction: main ? Axis.horizontal : Axis.vertical,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 34, child: Center(widthFactor: 1, child: icon)),
                SizedBox(width: main ? 8 : 0, height: main ? 0 : 3),
                Flexible(
                  child: Text(
                    label,
                    maxLines: main ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: main
                        ? Type.label.copyWith(color: ink, fontSize: 17)
                        : Type.smallStrong.copyWith(color: ink, height: 1.2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Says "Marked" for a moment after every mark, right where the thumb was. A
/// message over the plate would cover the pause button.
class _Mark extends ConsumerWidget {
  const _Mark({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marks = ref.watch(myLiveTrekProvider.select((live) => live.marks.length));
    return TweenAnimationBuilder<double>(
      key: ValueKey(marks),
      tween: Tween(begin: marks == 0 ? 0 : 1, end: 0),
      duration: const Duration(milliseconds: 2400),
      builder: (_, fresh, _) => _PlateButton(
        label: fresh > 0 ? 'Marked' : 'Mark spot',
        icon: Icon(fresh > 0 ? Icons.push_pin_rounded : Icons.push_pin_outlined, size: 27),
        onTap: onTap,
      ),
    );
  }
}

/// A quarter litre with one tap. The bottle fills as the day goes on, and asks
/// for a drink when the last one is long ago.
class _Drink extends ConsumerWidget {
  const _Drink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:ml, :thirsty) = ref.watch(
      myLiveTrekProvider.select((l) => (ml: l.waterMl, thirsty: l.wantsWater)),
    );
    final plate = _plateOf(context);
    final ink = thirsty ? plate.fill : plate.text;
    final litres = (ml / 1000)
        .toStringAsFixed(ml % 1000 == 0 ? 0 : 2)
        .replaceFirst(RegExp(r'(?<=\.\d)0$'), '');
    final label = thirsty
        ? 'Drink now'
        : ml == 0
        ? 'Drink'
        : '$litres litre${ml > 1000 ? 's' : ''}';
    return AnimatedContainer(
      duration: Motion.settle,
      decoration: BoxDecoration(
        color: thirsty ? plate.text : plate.text.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Pressable(
        onTap: onTap,
        depth: .05,
        label:
            '${thirsty ? 'Time to drink. ' : ''}Note a quarter litre of water. $litres litres so far',
        // Two taps are half a litre.
        name: 'Note a quarter litre of water',
        focusRadius: BorderRadius.circular(15),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 34,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: ml == 0 ? 0 : ((ml - 1) % 1000 + 1) / 1000),
                duration: Motion.reduced(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 700),
                curve: Motion.cross,
                builder: (_, level, _) =>
                    CustomPaint(size: const Size(20, 34), painter: _BottlePainter(level, ink)),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.smallStrong.copyWith(color: ink, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottlePainter extends CustomPainter {
  _BottlePainter(this.level, this.ink);

  final double level;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * .12, h * .27, w * .76, h * .70),
      const Radius.circular(5),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    if (level > 0) {
      canvas
        ..save()
        ..clipRRect(body)
        ..drawRect(
          Rect.fromLTRB(0, body.bottom - body.height * level, w, h),
          Paint()..color = const Color(0xFF3FA9C9),
        )
        ..restore();
    }
    canvas
      ..drawRRect(body, pen)
      ..drawLine(Offset(w * .34, h * .27), Offset(w * .34, h * .16), pen)
      ..drawLine(Offset(w * .66, h * .27), Offset(w * .66, h * .16), pen)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * .26, h * .03, w * .48, h * .11),
          const Radius.circular(2),
        ),
        Paint()..color = ink,
      );
  }

  @override
  bool shouldRepaint(_BottlePainter old) => old.level != level || old.ink != ink;
}

/// Ends the walk only when held down, so that a glove or a wet pocket cannot.
/// Screen readers get a plain button.
class HoldToFinish extends StatefulWidget {
  const HoldToFinish({required this.onHeld, super.key});

  final VoidCallback onHeld;

  @override
  State<HoldToFinish> createState() => _HoldToFinishState();
}

class _HoldToFinishState extends State<HoldToFinish> with SingleTickerProviderStateMixin {
  late final _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    reverseDuration: Motion.base,
    // The wait is a lock, not a movement, so it keeps its length on a phone
    // that plays no animations.
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);

  /// They let go too soon, so the words have to explain.
  bool _tooSoon = false;
  int _beat = 0;

  @override
  void initState() {
    super.initState();
    _fill.addListener(() {
      final beat = (_fill.value * 5).floor();
      if (beat > _beat) Haptics.tick();
      _beat = beat;
    });
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    Haptics.strike();
    _fill.value = 0;
    widget.onHeld();
  }

  /// How many fingers are on it. A second one or a palm may come and go.
  int _fingers = 0;

  void _touch() {
    if (_fingers++ == 0) _fill.forward();
  }

  void _letGo() {
    if (--_fingers > 0) return;
    // Also when it was let go before the first frame: a tap is not a hold.
    if (!_fill.isAnimating) return;
    _fill.reverse();
    setState(() => _tooSoon = true);
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _plateOf(context).text;
    return Semantics(
      button: true,
      label: 'Finish the walk',
      onTap: widget.onHeld,
      excludeSemantics: true,
      child: SecondTap.held(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _touch(),
          onPointerUp: (_) => _letGo(),
          onPointerCancel: (_) => _letGo(),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: AnimatedBuilder(
              animation: _fill,
              builder: (_, words) => Stack(
                fit: StackFit.expand,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: clamp01(_fill.value),
                    child: ColoredBox(color: text.withValues(alpha: .26)),
                  ),
                  words!,
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 34,
                      child: Icon(Icons.sports_score_rounded, size: 29, color: text),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _tooSoon ? 'Keep holding' : 'Hold to finish',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.smallStrong.copyWith(color: text, height: 1.2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
