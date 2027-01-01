import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';

/// Whether a trek can be walked at all, and since when that is known. Stands
/// next to anything here that plans one.
class AccessTag extends ConsumerWidget {
  const AccessTag(this.trekId, {this.note = false, super.key});

  final String trekId;

  /// Adds the rules in full.
  final bool note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    if (trek == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 9,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Tag(trek.access.label, tone: trek.access.tone, icon: trek.access.icon),
            Text(
              'Checked on ${Format.date(DateTime.parse(trek.checkedOn))}',
              style: Type.small.soft(context),
            ),
          ],
        ),
        if (note && trek.accessNote.isNotEmpty) ...[
          const SizedBox(height: 9),
          Text(trek.accessNote, style: Type.body.copyWith(fontSize: 15).ink(context)),
        ],
      ],
    );
  }
}

extension on Access {
  Tone get tone => switch (this) {
    Access.open => Tone.good,
    Access.seasonal || Access.permitOnly => Tone.info,
    Access.restricted || Access.closed => Tone.warn,
  };

  IconData get icon => switch (this) {
    Access.open => Icons.check_circle_outline_rounded,
    Access.seasonal => Icons.calendar_month_rounded,
    Access.permitOnly => Icons.badge_outlined,
    Access.restricted => Icons.error_outline_rounded,
    Access.closed => Icons.block_rounded,
  };
}
