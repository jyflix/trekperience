import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/heights.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/models/trek.dart';

/// The trail in a few sentences, and what people remember of it.
class StorySection extends StatelessWidget {
  const StorySection({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('What it is like', padding: EdgeInsets.only(top: 38, bottom: 10)),
        HeightText(trek.story, style: Type.body.ink(context)),
        const SizedBox(height: 14),
        for (final highlight in trek.highlights) _Highlight(highlight),
      ],
    ),
  );
}

class _Highlight extends ConsumerWidget {
  const _Highlight(this.text);

  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Peaks(level: 1, of: 1, height: 13, color: context.palette.sunInk),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: SnugText(
            ref.heightsIn(text),
            lines: null,
            style: Type.bodyStrong.ink(context).copyWith(height: 1.3),
          ),
        ),
      ],
    ),
  );
}
