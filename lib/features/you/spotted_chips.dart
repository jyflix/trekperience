import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../domain/domain.dart';

/// What lives along the trek, to tick off.
class SpottedChips extends StatelessWidget {
  const SpottedChips({
    required this.trek,
    required this.spotted,
    required this.onToggle,
    super.key,
  });

  final Trek trek;
  final Set<String> spotted;

  /// Null for someone who may only look.
  final ValueChanged<String>? onToggle;

  @override
  Widget build(BuildContext context) {
    // A trek's list may have changed since they ticked something.
    final others = spotted.difference({...trek.fauna, ...trek.flora});
    final all = [...trek.fauna, ...trek.flora, ...others];
    if (all.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Spotted'),
        Text(switch (spotted.length) {
          0 => 'Tick what you saw. All of these live along this trek.',
          final seen => '$seen of ${all.length} that live along this trek.',
        }, style: Type.body.soft(context)),
        const SizedBox(height: 14),
        for (final (i, names) in [
          [...trek.fauna],
          [...trek.flora, ...others],
        ].indexed)
          if (names.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in names)
                    PickChip(
                      label: commonName(name),
                      icon: spotted.contains(name)
                          ? Icons.check_rounded
                          : i == 0
                          ? Icons.pets_outlined
                          : Icons.local_florist_outlined,
                      picked: spotted.contains(name),
                      onTap: onToggle == null ? null : () => onToggle!(name),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

/// "Nagkesar (Mesua ferrea)" is "Nagkesar" to whoever saw it.
String commonName(String name) {
  final short = name.replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '');
  return short.isEmpty ? name : short;
}
