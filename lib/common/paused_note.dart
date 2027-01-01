import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/palette.dart';
import '../core/theme/type.dart';
import '../core/ui/layout.dart';
import '../data/store/notices.dart';
import '../data/store/users.dart';

/// Tells somebody that their account is paused, why, and what still works, in
/// the words the store sent them. Takes no room for anybody else.
class PausedNote extends ConsumerWidget {
  const PausedNote({this.padding = const EdgeInsets.only(top: 18), super.key});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(currentUserProvider)?.suspended ?? false)) return const SizedBox.shrink();
    final c = context.palette;
    final why = ref
        .watch(myNoticesProvider)
        .where((notice) => notice.title == 'Your account is paused')
        .firstOrNull;
    return Padding(
      padding: padding,
      child: Panel(
        color: c.warnWash,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.pause_circle_outline_rounded, color: c.warn, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your account is paused', style: Type.heading.ink(context)),
                  const SizedBox(height: 4),
                  Text(
                    why?.body ?? 'You can look around and send an SOS, nothing else for now.',
                    style: Type.body.ink(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
