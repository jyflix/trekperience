import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';

/// One step of the booking flow: what it asks, what went wrong, and the rest.
class StepFrame extends StatefulWidget {
  const StepFrame({required this.title, required this.children, this.trouble, super.key});

  final String title;
  final String? trouble;
  final List<Widget> children;

  @override
  State<StepFrame> createState() => _StepFrameState();
}

class _StepFrameState extends State<StepFrame> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.trouble != null) _showTrouble();
  }

  @override
  void didUpdateWidget(StepFrame old) {
    super.didUpdateWidget(old);
    if (widget.trouble != null && widget.trouble != old.trouble) _showTrouble();
  }

  /// What went wrong stands at the top, and they may be far down the page.
  void _showTrouble() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
  });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ground = context.palette.ground;
    return Stack(
      children: [
        ListView(
          controller: _scroll,
          key: PageStorageKey(widget.title),
          padding: const EdgeInsets.fromLTRB(Space.gutter, 14, Space.gutter, 30),
          children: [
            Semantics(header: true, child: Text(widget.title, style: Type.title.ink(context))),
            const SizedBox(height: 16),
            if (widget.trouble case final trouble?) ...[
              Ascend(key: ValueKey(trouble), rise: 10, child: TroubleNote(trouble)),
              const SizedBox(height: 16),
            ],
            ...widget.children,
          ],
        ),
        // Lets the page disappear under the ridge instead of being cut off.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 14,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [ground, ground.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What stands in the way, said where it can be put right.
class TroubleNote extends StatelessWidget {
  const TroubleNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        decoration: BoxDecoration(color: c.dangerWash, borderRadius: Corners.controlAll),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, size: 21, color: c.danger),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: Type.bodyStrong.ink(context))),
          ],
        ),
      ),
    );
  }
}
