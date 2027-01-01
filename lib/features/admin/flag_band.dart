import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/settings.dart';
import 'flag_words.dart';

/// What has been switched off, or a drill that is running. Takes no room when
/// everything is as usual.
class FlagBands extends ConsumerWidget {
  const FlagBands({this.only = PlatformFlag.values, this.action, super.key});

  /// The ones this screen has to know about.
  final List<PlatformFlag> only;

  /// What can be done about it right here. Without it a tap goes to the
  /// controls.
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(flagsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final flag in only)
          if (!flag.isUsual(flags))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Band(flag, action: action),
            ),
      ],
    );
  }
}

class _Band extends StatelessWidget {
  const _Band(this.flag, {required this.action});

  final PlatformFlag flag;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (wash, ink) = (flag == PlatformFlag.drill ? Tone.info : Tone.warn).of(c);
    return Panel(
      color: wash,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: action == null ? () => context.push(Routes.controls) : null,
      child: Row(
        children: [
          Icon(flag.unusualIcon, color: ink, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(flag.unusual, style: Type.bodyStrong.copyWith(color: c.ink, height: 1.3)),
                const SizedBox(height: 2),
                Text(flag.effect, style: Type.small.ink(context)),
                if (action case (final label, final act)?) ...[
                  const SizedBox(height: 10),
                  QuietButton(label: label, onPressed: act),
                ],
              ],
            ),
          ),
          if (action == null) ...[
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: ink, size: 22),
          ],
        ],
      ),
    );
  }
}
