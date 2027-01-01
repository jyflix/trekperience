import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';

/// Something the leader wants nobody to miss.
typedef Note = ({String id, String by, String text, DateTime at});

/// The leader's word on a slip of paper, held by one pin. It swings when it is
/// pinned up, and comes to rest. Tap it to read all of it.
class PinnedNote extends StatefulWidget {
  const PinnedNote({required this.notes, required this.roomy, this.lines = 3, super.key});

  /// Newest first, and never empty.
  final List<Note> notes;

  /// How much of the newest one shows before it is tapped.
  final int lines;

  /// Whether there is room to read all of it in place. On a small phone it
  /// opens in a sheet instead.
  final bool roomy;

  @override
  State<PinnedNote> createState() => _PinnedNoteState();
}

class _PinnedNoteState extends State<PinnedNote> with SingleTickerProviderStateMixin {
  late final _swing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  bool _open = false;

  /// Pinned up while someone watches, as opposed to hanging there already.
  bool _fresh = false;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    Motion.reduced(context) ? _swing.value = 1 : _swing.forward();
  }

  @override
  void didUpdateWidget(PinnedNote old) {
    super.didUpdateWidget(old);
    if (widget.notes.first.id == old.notes.first.id) return;
    _fresh = widget.notes.length >= old.notes.length;
    _open = false;
    Haptics.strike();
    if (!Motion.reduced(context)) _swing.forward(from: 0);
  }

  @override
  void dispose() {
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: _toggle,
      depth: .012,
      focusRadius: const BorderRadius.all(Radius.circular(6)),
      child: AnimatedBuilder(
        animation: _swing,
        builder: (_, child) {
          final t = _swing.value;
          final lean = math.exp(-4.2 * t) * (1 - t) * math.cos(t * math.pi * 5.4);
          return Transform(
            alignment: Alignment.topCenter,
            origin: const Offset(0, _PaperPainter.pin),
            transform: Matrix4.rotationZ(lean * (_fresh ? .085 : .05))
              ..scaleByDouble(1 + _drop(t), 1 + _drop(t), 1, 1),
            child: child,
          );
        },
        child: CustomPaint(
          painter: _PaperPainter(c),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 23, 16, 13),
            child: Grow(child: _open ? _all(context) : _newest(context)),
          ),
        ),
      ),
    );
  }

  void _toggle() {
    if (widget.roomy) {
      setState(() => _open = !_open);
      return;
    }
    showTrailSheet<void>(
      context,
      title: widget.notes.length == 1 ? 'Pinned up' : 'Pinned up, newest first',
      builder: (_) => _NoteList(widget.notes),
    );
  }

  Widget _all(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .34),
    child: SingleChildScrollView(child: _NoteList(widget.notes)),
  );

  Widget _newest(BuildContext context) {
    final c = context.palette;
    final first = widget.notes.first, more = widget.notes.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(first.by, style: Type.smallStrong.copyWith(color: c.sunInk)),
        const SizedBox(height: 2),
        Text(
          first.text,
          maxLines: widget.lines,
          overflow: TextOverflow.ellipsis,
          style: Type.body.copyWith(color: c.ink, height: 1.34),
        ),
        if (more > 0) ...[
          const SizedBox(height: 4),
          Text(
            'and ${Format.plural(more, 'more note', 'more notes')}',
            style: Type.small.soft(context),
          ),
        ],
      ],
    );
  }

  /// A new one comes down on to the board from the reader's side.
  double _drop(double t) => _fresh ? .16 * math.pow(1 - clamp01(t / .16), 2).toDouble() : 0;
}

/// Everything that hangs there, each with who wrote it and when.
class _NoteList extends StatelessWidget {
  const _NoteList(this.notes);

  final List<Note> notes;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, note) in notes.indexed) ...[
          if (i > 0) const SizedBox(height: 14),
          Text(
            '${note.by}, ${Format.day(note.at)}',
            style: Type.smallStrong.copyWith(color: c.sunInk),
          ),
          const SizedBox(height: 2),
          Text(note.text, style: Type.body.copyWith(color: c.ink, height: 1.34)),
        ],
      ],
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.c);

  final Palette c;

  /// How far the pin is below the upper edge.
  static const pin = 11.0;

  @override
  void paint(Canvas canvas, Size size) {
    const corner = Radius.circular(5), fold = 15.0;
    final w = size.width, h = size.height;
    final paper = Path()
      ..moveTo(5, 0)
      ..lineTo(w - 5, 0)
      ..arcToPoint(Offset(w, 5), radius: corner)
      ..lineTo(w, h - fold)
      ..lineTo(w - fold, h)
      ..lineTo(5, h)
      ..arcToPoint(Offset(0, h - 5), radius: corner)
      ..lineTo(0, 5)
      ..arcToPoint(const Offset(5, 0), radius: corner)
      ..close();
    final crease = Color.lerp(c.sunWash, c.sunInk, .28)!;
    canvas
      ..drawPath(paper, Paint()..color = c.sunWash)
      ..drawPath(
        Path()
          ..moveTo(w, h - fold)
          ..lineTo(w - fold, h - fold)
          ..lineTo(w - fold, h)
          ..close(),
        Paint()..color = crease,
      );
    final head = Offset(w / 2, pin);
    canvas
      ..drawCircle(head.translate(1, 2), 5.5, Paint()..color = crease)
      ..drawCircle(head, 5.5, Paint()..color = const Color(0xFFCF3040))
      ..drawCircle(head.translate(-1.6, -1.6), 1.6, Paint()..color = const Color(0xFFF4A3AB));
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.c != c;
}
