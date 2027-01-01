import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../domain/domain.dart';
import 'lesson_art.dart';

/// The cards of a lesson in a pile. A card is pushed up the slope and over the
/// edge, and the next one lies underneath. Pulling down brings the last one
/// back.
class CardPile extends StatefulWidget {
  const CardPile({
    required this.lesson,
    required this.at,
    required this.onAt,
    required this.onLast,
    super.key,
  });

  final Lesson lesson;

  /// The card on top.
  final int at;
  final ValueChanged<int> onAt;

  /// Somebody pushed the last card away.
  final VoidCallback onLast;

  @override
  State<CardPile> createState() => _CardPileState();
}

class _CardPileState extends State<CardPile> with SingleTickerProviderStateMixin {
  /// Cards gone over the edge. A fraction is a card on its way.
  late final _gone = AnimationController.unbounded(vsync: this, value: widget.at.toDouble());
  double _tall = 400;

  int get _count => widget.lesson.cards.length;

  static final _slide = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 520),
    bounce: .06,
  );

  void _settle(double speed) {
    final to = widget.at.toDouble();
    if (Motion.reduced(context)) {
      _gone.value = to;
      return;
    }
    _gone.animateWith(SpringSimulation(_slide, _gone.value, to, speed));
  }

  @override
  void didUpdateWidget(CardPile old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) _settle(_gone.velocity);
  }

  void _drag(DragUpdateDetails drag) {
    final low = widget.at == 0 ? 0.0 : widget.at - 1.0;
    _gone.value = (_gone.value - drag.delta.dy / _tall).clamp(low, widget.at + .96);
  }

  void _letGo(DragEndDetails drag) {
    final speed = -drag.velocity.pixelsPerSecond.dy / _tall;
    final moved = _gone.value - widget.at + speed * .16;
    if (moved > .24) {
      Haptics.land();
      if (widget.at + 1 >= _count) {
        _settle(0);
        widget.onLast();
      } else {
        widget.onAt(widget.at + 1);
      }
    } else if (moved < -.24 && widget.at > 0) {
      Haptics.tick();
      widget.onAt(widget.at - 1);
    } else {
      _settle(speed);
    }
  }

  @override
  void dispose() {
    _gone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _tall = box.maxHeight;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) => _gone.stop(),
        onVerticalDragUpdate: _drag,
        onVerticalDragEnd: _letGo,
        onVerticalDragCancel: () => _settle(0),
        child: AnimatedBuilder(
          animation: _gone,
          builder: (context, _) {
            final at = _gone.value;
            final top = at.floor().clamp(0, _count - 1);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                // From the bottom of the pile up. What lies deeper than the
                // next card would never be seen.
                for (final i in [top + 2, top + 1, top])
                  if (i < _count) _place(i, at, box.biggest),
              ],
            );
          },
        ),
      );
    },
  );

  Widget _place(int i, double at, Size size) {
    final gone = math.max(0.0, at - i), under = math.max(0.0, i - at);
    return Positioned.fill(
      key: ValueKey(i),
      child: Transform(
        alignment: Alignment.bottomLeft,
        transform:
            Matrix4.translationValues(
                // Up the slope means a little to the right as well.
                gone * size.width * .42,
                -gone * (size.height * 1.2 + 120) + under * 11,
                0,
              )
              ..rotateZ(gone * .16)
              ..scaleByDouble(1 - under * .045, 1 - under * .02, 1, 1),
        child: ExcludeSemantics(
          excluding: i != widget.at,
          child: Opacity(
            opacity: clamp01(2 - under),
            child: RepaintBoundary(
              child: _Card(
                lesson: widget.lesson,
                index: i,
                alive: under < .5,
                // Cards below are in the shade of the one on top.
                shade: clamp01(under),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.lesson,
    required this.index,
    required this.alive,
    required this.shade,
  });

  final Lesson lesson;
  final int index;
  final bool alive;
  final double shade;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final art = LessonArt.of(lesson.id, index);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(c.surface, c.sunken, shade),
        borderRadius: Corners.cardAll,
        border: Border.all(color: c.line),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          const side = 20.0;
          final width = box.maxWidth - side * 2 - 2;
          final words = lesson.cards[index];
          final scaler = MediaQuery.textScalerOf(context);
          final head = scaler.scale(18) + 14;
          double tall(TextStyle style) {
            final text = TextPainter(
              text: TextSpan(text: words, style: style.asThePhoneHasIt(context)),
              textDirection: TextDirection.ltr,
              textScaler: scaler,
            )..layout(maxWidth: width);
            final height = text.height;
            text.dispose();
            return height;
          }

          final room = box.maxHeight - side * 2 - 2 - head;
          // The drawing gives way before the words do, down to a point.
          TextStyle style(double size) => Type.title.copyWith(fontSize: size, height: 1.28);
          final whole = width / ArtPen.sheet.aspectRatio;
          final sizes = art == null
              ? const [28.0, 25.0, 22.0, 19.5]
              : const [25.0, 23.0, 21.0, 19.0];
          final size = sizes.firstWhere(
            (size) => tall(style(size)) + (art == null ? 0 : whole + 18) <= room,
            orElse: () => sizes.last,
          );
          final needed = tall(style(size));
          final left = room - needed - 18;
          // Smaller than this, nobody could read what is written in it.
          final squeezed = math.min(whole, 148.0);
          final artTall = art == null ? 0.0 : (left < squeezed ? whole : math.min(whole, left));
          final fits = needed + (art == null ? 0 : artTall + 18) <= room;

          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: head,
                child: Text(
                  '${lesson.title}, ${index + 1} of ${lesson.cards.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.smallStrong.soft(context),
                ),
              ),
              if (fits) const Spacer(),
              if (art != null) ...[
                SizedBox(
                  height: artTall,
                  child: Center(child: LessonArtView(art, alive: alive)),
                ),
                const SizedBox(height: 18),
              ],
              Text(words, style: style(size).ink(context)),
              if (fits) const Spacer(flex: 2),
            ],
          );
          const padding = EdgeInsets.all(side);
          // Large letters on a small phone: then the words scroll, and the
          // button turns the cards.
          return fits
              ? Padding(padding: padding, child: body)
              : ClipRRect(
                  borderRadius: Corners.cardAll,
                  child: SingleChildScrollView(
                    key: PageStorageKey('card-$index'),
                    padding: padding,
                    // Or the edge of the next card shows half a line.
                    child: Opacity(opacity: clamp01((1 - shade) * 2), child: body),
                  ),
                );
        },
      ),
    );
  }
}
