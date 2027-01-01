import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/motion.dart';
import '../core/motion/rolling_number.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/ui/layout.dart';
import '../data/store/users.dart';
import 'attempt.dart';

/// Asks for the one figure no readiness can do without, right where it is
/// missed, and puts it into the profile.
Future<void> askLongestWalk(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'Your longest walk in one day',
  builder: (_) => const _LongestWalk(),
);

class _LongestWalk extends ConsumerStatefulWidget {
  const _LongestWalk();

  @override
  ConsumerState<_LongestWalk> createState() => _LongestWalkState();
}

class _LongestWalkState extends ConsumerState<_LongestWalk> {
  static const _most = 50;

  late int _km = switch (ref.read(currentUserProvider)?.fitness.longestWalkKm ?? 0) {
    0 => 10,
    final known => known.clamp(1, _most),
  };

  void _save() {
    final saved = attemptDo(
      context,
      () => ref
          .read(usersProvider.notifier)
          .updateMe((me) => me.copyWith(fitness: me.fitness.copyWith(longestWalkKm: _km))),
    );
    if (saved) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('In the hills or in the city. A rough figure will do.', style: Type.body.soft(context)),
      const SizedBox(height: 18),
      ExcludeSemantics(
        child: RollingNumber(
          _km,
          suffix: '\u00a0km',
          style: Type.figure(44).ink(context),
          suffixStyle: Type.figure(24).soft(context),
          duration: Motion.quick,
        ),
      ),
      MergeSemantics(
        child: Semantics(
          label: 'Longest walk in one day',
          child: Slider(
            value: _km.toDouble(),
            min: 1,
            max: _most.toDouble(),
            divisions: _most - 1,
            semanticFormatterCallback: (km) => '${km.round()} kilometres',
            onChanged: (km) {
              if (km.round() == _km) return;
              Haptics.tick();
              setState(() => _km = km.round());
            },
          ),
        ),
      ),
      const SizedBox(height: 14),
      SunButton(label: 'Save', onPressed: _save),
    ],
  );
}
