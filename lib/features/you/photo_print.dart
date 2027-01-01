import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import 'photo_album.dart';

/// A photo printed on paper, held by a wooden peg.
class PhotoPrint extends StatelessWidget {
  const PhotoPrint({required String this.path, this.seed = 0, super.key}) : child = null;

  /// The place where one could hang.
  const PhotoPrint.blank({required Widget this.child, super.key}) : path = null, seed = 0;

  final String? path;
  final Widget? child;
  final int seed;

  static const width = 148.0;
  static const height = 190.0;

  /// The length of the peg, half of it above the rope.
  static const peg = 26.0;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final isBlank = path == null;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned.fill(
            top: peg * .62,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isBlank ? c.surface : const Color(0xFFFBFAF6),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: isBlank ? c.line : const Color(0x1F0E1D26)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                child: path == null
                    ? child
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox.expand(child: JournalPhoto(path!)),
                      ),
              ),
            ),
          ),
          const CustomPaint(size: Size(9, peg), painter: _PegPainter()),
        ],
      ),
    );
  }
}

/// Two halves of wood and the wire between them.
class _PegPainter extends CustomPainter {
  const _PegPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final half = Radius.circular(size.width * .3);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, half),
        Paint()..color = const Color(0xFFE2B071),
      )
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          size.width * .52,
          0,
          size.width,
          size.height,
          topRight: half,
          bottomRight: half,
        ),
        Paint()..color = const Color(0xFFC08B4C),
      )
      ..drawRect(
        Rect.fromLTWH(-.8, size.height * .42, size.width + 1.6, 2.6),
        Paint()..color = const Color(0xFF6B7780),
      );
  }

  @override
  bool shouldRepaint(_PegPainter old) => false;
}
