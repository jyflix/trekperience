import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../data/store/users.dart';

/// What people said was wrong with a post, each on a slip stuck to its lower
/// edge. Only moderators ever see them.
///
/// As [drop] goes from 0 to 1 they come unstuck and fall.
class ReportSlips extends StatelessWidget {
  const ReportSlips(this.reports, {required this.drop, super.key});

  /// Who, and in which words.
  final Map<String, String> reports;
  final Animation<double> drop;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, -12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, MapEntry(key: by, value: why)) in reports.entries.indexed)
            AnimatedBuilder(
              animation: drop,
              builder: (context, slip) {
                final t = clamp01(drop.value * 1.5 - i * .14);
                // Falls like paper: slowly at first, and turning.
                final fall = t * t;
                return Transform.translate(
                  offset: Offset(math.sin(t * 5 + i) * 22 * t, fall * 420),
                  child: Transform.rotate(
                    angle: const [-.014, .018, -.008][i % 3] + (i.isEven ? 1 : -1) * t * .9,
                    child: Opacity(opacity: clamp01(1.6 - t * 1.6), child: slip),
                  ),
                );
              },
              child: _Slip(by: by, why: why),
            ),
        ],
      ),
    ),
  );
}

class _Slip extends ConsumerWidget {
  const _Slip({required this.by, required this.why});

  final String by;
  final String why;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final name = ref.watch(userByIdProvider(by))?.name ?? 'Someone who has left';
    return Pressable(
      onTap: () => context.push(Routes.person(by)),
      depth: .04,
      label: '$why. Reported by $name',
      focusRadius: BorderRadius.circular(4),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.fromLTRB(11, 9, 14, 10),
        decoration: BoxDecoration(
          color: c.sunWash,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: c.sunInk.withValues(alpha: .28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.flag_rounded, size: 16, color: c.danger),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(why, style: Type.smallStrong.ink(context)),
                  const SizedBox(height: 2),
                  Text(name, style: Type.small.soft(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
