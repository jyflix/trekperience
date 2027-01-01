import 'package:material_ui/material_ui.dart';

import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';

/// The way back. It floats on the scene, and once the scene has scrolled away
/// it gets a bar of its own so that nothing runs underneath it.
class QuizBar extends StatelessWidget {
  const QuizBar({
    required this.scroll,
    required this.covers,
    required this.title,
    required this.leaves,
    required this.onBack,
    required this.onLeave,
    super.key,
  });

  final ScrollController scroll;

  /// The height of the scene above the page.
  final double covers;
  final String title;

  /// Whether going back leaves the quiz.
  final bool leaves;
  final VoidCallback onBack;

  /// Straight out, for someone who would otherwise go back through every
  /// question.
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final pad = MediaQuery.paddingOf(context);
    final height = pad.top + 62;
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) {
        final gone = scroll.hasClients ? scroll.offset - (covers - height - 24) : -1.0;
        final t = clamp01(gone / 24);
        // Its name follows once the heading has gone under.
        final named = clamp01((gone - 90) / 24);
        return AnnotatedRegion(
          value: t > .5 ? TrailTheme.bars(c) : TrailTheme.overScene,
          child: Container(
            height: height,
            color: c.ground.withValues(alpha: t),
            padding: Space.pageOf(context).copyWith(top: pad.top + 8),
            alignment: Alignment.topLeft,
            child: Row(
              children: [
                RoundAction(
                  icon: leaves ? Icons.close_rounded : Icons.arrow_back_rounded,
                  label: leaves ? 'Close' : 'Back',
                  onPressed: onBack,
                  onScene: t < .5,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: named,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.heading.ink(context),
                      ),
                    ),
                  ),
                ),
                if (!leaves)
                  RoundAction(
                    icon: Icons.close_rounded,
                    label: 'Close',
                    onPressed: onLeave,
                    onScene: t < .5,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
