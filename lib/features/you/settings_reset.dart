import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/reset.dart';
import 'hold_bar.dart';

/// Says exactly what goes and what stays before the demo starts over.
Future<void> showResetSheet(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'Start the demo afresh?',
  builder: (sheet) => Consumer(
    builder: (_, ref, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Part(
          icon: Icons.remove_rounded,
          title: 'This goes, for every account',
          lines: [
            'Trips you booked, and bills you split',
            'Walks, notes, photos and stamps you added',
            'Posts, comments, reviews and messages',
            'Changes to profiles and roles',
          ],
          gone: true,
        ),
        const SizedBox(height: 18),
        const _Part(
          icon: Icons.check_rounded,
          title: 'This stays',
          lines: [
            'Day or night, movement, units, weather and reminders',
            'The photos in your phone’s own gallery',
          ],
          gone: false,
        ),
        const SizedBox(height: 18),
        Text('You will be signed out. Nothing can be brought back.', style: Type.body.ink(sheet)),
        const SizedBox(height: 18),
        HoldBar(
          label: 'Hold to start afresh',
          onConfirmed: () {
            final reset = ref.read(demoResetProvider);
            Navigator.of(sheet).pop();
            reset();
          },
        ),
        const SizedBox(height: 10),
        QuietButton(
          label: 'Keep everything',
          expand: true,
          onPressed: () => Navigator.of(sheet).pop(),
        ),
      ],
    ),
  ),
);

class _Part extends StatelessWidget {
  const _Part({required this.icon, required this.title, required this.lines, required this.gone});

  final IconData icon;
  final String title;
  final List<String> lines;
  final bool gone;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Type.heading.ink(context)),
        const SizedBox(height: 6),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 19, color: gone ? c.danger : c.good),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(line, style: Type.body.soft(context))),
              ],
            ),
          ),
      ],
    );
  }
}
