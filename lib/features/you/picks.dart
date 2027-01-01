import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';

/// A few short answers under their question. One can be picked, or several
/// when [isPicked] says so for more than one.
class Picks<T> extends StatelessWidget {
  const Picks({
    required this.label,
    required this.options,
    required this.isPicked,
    required this.onPick,
    this.error,
    this.more,
    super.key,
  });

  final String label;
  final Map<T, String> options;
  final bool Function(T option) isPicked;
  final ValueChanged<T> onPick;
  final String? error;

  /// Shows the options that were left out.
  final VoidCallback? more;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (label.isNotEmpty) ...[
        Text(label, style: Type.smallStrong.ink(context)),
        const SizedBox(height: 10),
      ],
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: option, value: name) in options.entries)
            PickChip(label: name, picked: isPicked(option), onTap: () => onPick(option)),
          if (more != null)
            PickChip(label: 'More', icon: Icons.add_rounded, picked: false, onTap: more),
        ],
      ),
      if (error case final error?) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(error, style: Type.small.copyWith(color: context.palette.danger)),
        ),
      ],
    ],
  );
}
