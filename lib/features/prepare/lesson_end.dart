import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../domain/domain.dart';

/// What a finished lesson came to.
@immutable
class LessonResult {
  const LessonResult({
    required this.right,
    required this.of,
    required this.best,
    required this.xp,
    required this.saved,
  });

  /// Questions that were right the first time.
  final int right, of;

  /// The best score so far, this time included.
  final int best;
  final int xp;

  /// False when the store would not keep it.
  final bool saved;
}

/// The stone of the lesson is painted, with the score on it.
class LessonEnd extends StatefulWidget {
  const LessonEnd({required this.lesson, required this.number, required this.result, super.key});

  final Lesson lesson;
  final int number;
  final LessonResult result;

  @override
  State<LessonEnd> createState() => _LessonEndState();
}

class _LessonEndState extends State<LessonEnd> {
  bool _painted = false;
  Timer? _wait;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_painted || _wait != null || !widget.result.saved) return;
    if (Motion.reduced(context)) {
      _painted = true;
      return;
    }
    // Long enough to see the bare stone first.
    _wait = Timer(const Duration(milliseconds: 620), () {
      Haptics.strike();
      setState(() => _painted = true);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final all = result.right == result.of;
    final short = MediaQuery.sizeOf(context).height < 700;
    final ink = _painted ? StonePaint.ink : context.palette.ink;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          SizedBox(
            height: short ? 76 : 118,
            child: result.saved ? PrayerFlags(height: short ? 76 : 118) : null,
          ),
          RoadStone(
            cap: context.palette.sun,
            width: short ? 118 : 156,
            unpainted: !_painted,
            seed: widget.number * 5 + 1,
            onCap: const Icon(Icons.check_rounded, color: StonePaint.ink),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${result.right}',
                  textScaler: TextScaler.noScaling,
                  style: Type.figure(56, weight: 720).copyWith(color: ink),
                ),
                const SizedBox(height: 2),
                Text(
                  'of ${result.of}',
                  textScaler: TextScaler.noScaling,
                  style: Type.smallStrong.copyWith(color: ink),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Padding(
            padding: Space.pageOf(context),
            child: Column(
              children: Ascend.all(from: 3, [
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    '${widget.lesson.title}: done',
                    textAlign: TextAlign.center,
                    style: Type.display.ink(context).copyWith(fontSize: 27),
                  ),
                ),
                const SizedBox(height: 8),
                Text(_words(all), textAlign: TextAlign.center, style: Type.body.soft(context)),
                if (result.xp > 0) ...[
                  const SizedBox(height: 16),
                  RollingNumber(
                    result.xp,
                    from: 0,
                    prefix: '+',
                    suffix: ' XP',
                    style: Type.figure(30).ink(context),
                    suffixStyle: Type.figure(18, weight: 560).soft(context),
                    duration: Motion.grand,
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  String _words(bool all) {
    final result = widget.result;
    if (!result.saved) return 'Your score could not be saved.';
    if (all) return 'Every question right the first time.';
    if (result.best > result.right) {
      return '${result.right} of ${result.of} right the first time. Your best is still '
          '${result.best}.';
    }
    return '${result.right} of ${result.of} right the first time. Come back any day for the rest.';
  }
}
