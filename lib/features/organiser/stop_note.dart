import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';

/// Says that nobody can book, and why, where an organiser would otherwise set
/// out to sell.
class StopNote extends StatelessWidget {
  const StopNote({required this.title, required this.detail, super.key});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      color: c.warnWash,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.pause_circle_outline_rounded, color: c.warn, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.bodyStrong.ink(context)),
                const SizedBox(height: 2),
                Text(detail, style: Type.small.ink(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
