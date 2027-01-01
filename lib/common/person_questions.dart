import 'package:material_ui/material_ui.dart';

import '../core/ui/picks.dart';

/// What somebody's emergency contact is to them.
class RelationPicks extends StatelessWidget {
  const RelationPicks({
    required this.picked,
    required this.onPick,
    this.was,
    this.error,
    super.key,
  });

  final String picked;
  final ValueChanged<String> onPick;

  /// What they said before. Nobody loses an answer that is not in the list.
  final String? was;
  final String? error;

  static const _usual = ['Mother', 'Father', 'Partner', 'Sister', 'Brother', 'Friend'];

  @override
  Widget build(BuildContext context) => Picks(
    label: 'Who are they to you?',
    options: {
      for (final one in {?was, picked, ..._usual})
        if (one.isNotEmpty) one: one,
    },
    isPicked: (one) => one == picked,
    error: error,
    onPick: onPick,
  );
}

/// Somebody's blood group, null when they are not sure.
class BloodGroupPicks extends StatelessWidget {
  const BloodGroupPicks({required this.picked, required this.onPick, super.key});

  final String? picked;
  final ValueChanged<String?> onPick;

  static const _groups = ['O+', 'A+', 'B+', 'AB+', 'O-', 'A-', 'B-', 'AB-'];

  @override
  Widget build(BuildContext context) => Picks<String?>(
    label: 'Blood group',
    options: {for (final group in _groups) group: group.replaceFirst('-', '−'), null: 'Not sure'},
    isPicked: (group) => group == picked,
    onPick: onPick,
  );
}
