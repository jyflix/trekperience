import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/trail_mark.dart';
import '../../domain/role.dart';

/// The app's mark, which paints itself when the page opens. A tap paints it
/// again in the cap of the next role, the way milestones change their colour
/// from road to road.
class CreditsMark extends StatefulWidget {
  const CreditsMark({super.key});

  @override
  State<CreditsMark> createState() => _CreditsMarkState();
}

class _CreditsMarkState extends State<CreditsMark> with SingleTickerProviderStateMixin {
  late final _paint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  /// Null is the yellow of the mark itself.
  Role? _road;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_paint.isDismissed) _start();
  }

  void _start() => Motion.reduced(context) ? _paint.value = 1 : _paint.forward(from: 0);

  void _next() {
    // The member's cap is the yellow it starts with.
    const roads = [null, Role.leader, Role.organiser, Role.explorer, Role.admin];
    setState(() => _road = roads[(roads.indexOf(_road) + 1) % roads.length]);
    _start();
  }

  @override
  void dispose() {
    _paint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mark = Pressable(
      onTap: _next,
      depth: .05,
      label: 'Trekperience. Paint the milestone again',
      focusRadius: Corners.controlAll,
      child: AnimatedBuilder(
        animation: _paint,
        builder: (_, _) => TrailMark(
          height: 148,
          t: Motion.cross.transform(_paint.value),
          sky: _road?.cap ?? TrailMark.capYellow,
        ),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Finding, preparing for and walking treks in India.', style: Type.title.ink(context)),
        const SizedBox(height: 8),
        Text(switch (_road) {
          null => 'Yellow cap: a national highway, or a member.',
          Role.leader => 'Green cap: a state highway, or a trek leader.',
          Role.organiser => 'Blue cap: here, an organiser.',
          Role.explorer => 'Orange cap: a village road, or an explorer.',
          _ => 'Black cap: here, an admin.',
        }, style: Type.small.soft(context)),
      ],
    );
    // Large letters need the whole width.
    return MediaQuery.sizeOf(context).width / (MediaQuery.textScalerOf(context).scale(10) / 10) <
            270
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [mark, const SizedBox(height: 18), words],
          )
        : Row(
            children: [
              mark,
              const SizedBox(width: 22),
              Expanded(child: words),
            ],
          );
  }
}
