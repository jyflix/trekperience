import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'passport_words.dart';

extension CapPaint on MilestoneCap {
  /// The same five paints that mark roles.
  Role get _role => switch (this) {
    MilestoneCap.orange => Role.explorer,
    MilestoneCap.yellow => Role.member,
    MilestoneCap.green => Role.leader,
    MilestoneCap.blue => Role.organiser,
    MilestoneCap.black => Role.admin,
  };

  Color get paint => _role.cap;
  Color get onPaint => _role.onCap;
}

/// A milestone from the passport as a stone by the road. What is still missing
/// is bare rock: the painter stops as far along as they have come.
class MilestoneStone extends StatelessWidget {
  const MilestoneStone(
    this.milestone, {
    this.width = 76,
    this.feet = false,
    this.painted = 1,
    super.key,
  });

  final Milestone milestone;
  final double width;
  final bool feet;

  /// For showing the painter at work, 0 to 1.
  final double painted;

  @override
  Widget build(BuildContext context) {
    final m = milestone;
    final seed = m.id.length + m.cap.index * 3;
    RoadStone stone({required bool bare}) => RoadStone(
      cap: m.cap.paint,
      width: width,
      seed: seed,
      unpainted: bare,
      onCap: m.unlocked ? Icon(Icons.check_rounded, color: m.cap.onPaint) : null,
      child: _Face(m, feet: feet, color: bare ? context.palette.ink : StonePaint.ink),
    );
    return Semantics(
      image: true,
      label:
          '${titleOf(m, feet: feet)}, '
          '${m.unlocked ? 'reached ${Format.date(m.unlockedAt!)}' : '${(m.progress * 100).floor()} percent'}',
      excludeSemantics: true,
      child: m.unlocked
          ? stone(bare: false)
          : Stack(
              children: [
                stone(bare: true),
                if (m.progress > 0)
                  ClipPath(clipper: _BrushEdge(m.progress), child: stone(bare: false)),
              ],
            ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.milestone, {required this.feet, required this.color});

  final Milestone milestone;
  final bool feet;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final id = milestone.id;
    final (value, unit) = switch (id) {
      _ when id.startsWith('alt-') => (
        Format.count(Format.altitudeValue(int.parse(id.substring(4)), feet: feet)),
        feet ? 'ft' : 'm',
      ),
      _ when id.startsWith('km-') => (id.substring(3), 'km'),
      'first-night' => ('1', 'night'),
      'ten-nights' => ('10', 'nights'),
      'three-regions' => ('3', 'regions'),
      'six-regions' => ('6', 'regions'),
      'six-ritus' => ('6', 'ritus'),
      'fort-keeper' => ('3', 'forts'),
      'three-lakes' => ('3', 'lakes'),
      'sharp-eyes' => ('10', 'finds'),
      _ => ('', ''),
    };
    if (value.isEmpty) {
      return Icon(
        id == 'monsoon-walker' ? Icons.water_drop_rounded : Icons.terrain_rounded,
        size: 34,
        color: color,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          textScaler: TextScaler.noScaling,
          style: Type.figure(30, weight: 720).copyWith(color: color),
        ),
        Text(
          unit,
          textScaler: TextScaler.noScaling,
          style: Type.caption.copyWith(color: color, fontSize: 13),
        ),
      ],
    );
  }
}

/// Where the brush stopped: not a ruler's edge.
class _BrushEdge extends CustomClipper<Path> {
  const _BrushEdge(this.share);

  final double share;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(-size.width, -4)
      ..lineTo(size.width * share, -4);
    for (var i = 0; i <= 18; i++) {
      final v = i / 18;
      final wobble = math.sin(v * 9 + share * 20) * .022 + math.sin(v * 31) * .012;
      path.lineTo(size.width * (share + wobble), size.height * v);
    }
    return path
      ..lineTo(-size.width, size.height + 4)
      ..close();
  }

  @override
  bool shouldReclip(_BrushEdge old) => old.share != share;
}
