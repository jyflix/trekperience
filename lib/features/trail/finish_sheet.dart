import 'package:material_ui/material_ui.dart';

import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/live/live_trek.dart';
import '../../domain/domain.dart';

/// How somebody ends a walk.
enum Ending {
  /// They did what they set out to do.
  done,

  /// They turned round. Logged as that, with everything they walked.
  turnedBack,

  /// Nothing is kept.
  discarded,
}

/// Asks how it went. Null when they would rather walk on.
Future<Ending?> askEnding(BuildContext context, {required Trek trek, required LiveTrek walk}) =>
    showTrailSheet<Ending>(
      context,
      title: walk.simulated ? 'Leave the simulated walk?' : 'How did it go?',
      builder: (_) => _Endings(trek: trek, walk: walk),
    );

class _Endings extends StatefulWidget {
  const _Endings({required this.trek, required this.walk});

  final Trek trek;
  final LiveTrek walk;

  @override
  State<_Endings> createState() => _EndingsState();
}

class _EndingsState extends State<_Endings> {
  /// Throwing a walk away takes a second look.
  bool _sure = false;

  void _choose(Ending ending) => Navigator.of(context).pop(ending);

  @override
  Widget build(BuildContext context) {
    final simulated = widget.walk.simulated;
    final high = widget.trek.high.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Option(
          title: simulated ? 'Jump to the end' : 'We did it',
          detail: simulated
              ? 'See the story of the whole trek.'
              : '$high, or whatever we set out to do.',
          icon: Icons.flag_rounded,
          onTap: () => _choose(Ending.done),
        ),
        const SizedBox(height: 10),
        _Option(
          title: simulated ? 'Turn back here' : 'We turned back',
          detail: simulated
              ? 'See the story as far as you came.'
              : 'A good decision. What you walked and climbed counts all the same.',
          icon: Icons.u_turn_left_rounded,
          onTap: () => _choose(Ending.turnedBack),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            QuietButton(label: 'Keep walking', onPressed: () => Navigator.of(context).pop()),
            _sure
                ? QuietButton(
                    label: 'Yes, throw it away',
                    icon: Icons.delete_outline_rounded,
                    danger: true,
                    onPressed: () => _choose(Ending.discarded),
                  )
                : QuietButton(
                    label: 'Throw it away',
                    onPressed: () => setState(() => _sure = true),
                  ),
          ],
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.detail,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String detail;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      depth: .02,
      label: '$title. $detail',
      focusRadius: Corners.cardAll,
      child: Container(
        constraints: const BoxConstraints(minHeight: 82),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        decoration: BoxDecoration(color: c.sunken, borderRadius: Corners.cardAll),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Type.title.ink(context)),
                  const SizedBox(height: 3),
                  Text(detail, style: Type.small.soft(context)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Icon(icon, size: 30, color: c.ink),
          ],
        ),
      ),
    );
  }
}
