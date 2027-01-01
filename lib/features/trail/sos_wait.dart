import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/catalog/safety_data.dart';
import 'signal_view.dart';

/// The three things to do until somebody comes, and how to answer a helicopter.
class WhileYouWait extends ConsumerWidget {
  const WhileYouWait({super.key});

  /// Both in the words of [Safety]: the rule that goes with every red flag, and
  /// the last sentence on fluid in the lungs.
  static const stay = 'Never leave the person alone.';
  static const warm = 'Keep them warm.';

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionTitle('While you wait'),
      const _Do(icon: Icons.groups_rounded, title: 'Stay together', text: stay),
      const _Do(icon: Icons.bedtime_rounded, title: 'Stay warm', text: warm),
      const _Do(
        icon: Icons.flashlight_on_rounded,
        title: 'Give signals',
        text: Safety.distressCall,
      ),
      const SizedBox(height: 4),
      QuietButton(
        label: 'Let the lantern signal',
        icon: Icons.light_mode_rounded,
        expand: true,
        onPressed: () {
          ref.read(signalWantedProvider.notifier).ask();
          context.push(Routes.lantern);
        },
      ),
      const SectionTitle('If a helicopter comes'),
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _Sign(bothUp: true, text: Safety.helicopterYes)),
          SizedBox(width: 20),
          Expanded(child: _Sign(bothUp: false, text: Safety.helicopterNo)),
        ],
      ),
      const SizedBox(height: 14),
      Text(Safety.helicopterDoNotWave, style: Type.bodyStrong.ink(context)),
      const SectionTitle('No signal?'),
      Text(
        'Calls and messages need a network. These do not: your position, the lantern and the '
        'compass.',
        style: Type.body.soft(context),
      ),
    ],
  );
}

class _Do extends StatelessWidget {
  const _Do({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 28, color: context.palette.ink),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Type.heading.ink(context)),
              const SizedBox(height: 1),
              Text(text, style: Type.body.soft(context)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A person standing in one of the two positions a pilot looks for.
class _Sign extends StatelessWidget {
  const _Sign({required this.bothUp, required this.text});

  final bool bothUp;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1.15,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.sunken,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
            ),
            child: CustomPaint(
              painter: _SignPainter(bothUp: bothUp, trousers: c.inkSoft),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(text, style: Type.small.ink(context)),
      ],
    );
  }
}

class _SignPainter extends CustomPainter {
  const _SignPainter({required this.bothUp, required this.trousers});

  final bool bothUp;
  final Color trousers;

  static const _jacket = Color(0xFFD92F45), _skin = Color(0xFF9A6A4B), _cap = Color(0xFFFFC426);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.height / 100;
    canvas
      ..translate(size.width / 2, size.height * .5)
      ..scale(u);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    pen
      ..color = trousers
      ..strokeWidth = 8.5;
    canvas
      ..drawLine(const Offset(-4, 10), const Offset(-7, 38), pen)
      ..drawLine(const Offset(4, 10), const Offset(7, 38), pen);
    pen
      ..color = _jacket
      ..strokeWidth = 8;
    // Seen from the front: the right arm is on the left.
    canvas
      ..drawLine(const Offset(-6, -14), const Offset(-24, -36), pen)
      ..drawLine(const Offset(6, -14), bothUp ? const Offset(24, -36) : const Offset(24, 8), pen)
      ..drawLine(const Offset(0, -12), const Offset(0, 8), pen..strokeWidth = 17);
    final skin = Paint()..color = _skin;
    canvas
      ..drawCircle(const Offset(-26, -39), 4.2, skin)
      ..drawCircle(bothUp ? const Offset(26, -39) : const Offset(26, 11), 4.2, skin)
      ..drawCircle(const Offset(0, -29), 7.6, skin)
      ..drawArc(
        Rect.fromCircle(center: const Offset(0, -30), radius: 8.2),
        3.14159,
        3.14159,
        true,
        Paint()..color = _cap,
      );
  }

  @override
  bool shouldRepaint(_SignPainter old) => old.bothUp != bothUp || old.trousers != trousers;
}
