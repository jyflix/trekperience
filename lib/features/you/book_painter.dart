import 'dart:math' as math;
import 'dart:ui' as ui show Image, Picture, PictureRecorder;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/passport_paper.dart';
import 'bent_page.dart';
import 'book_pages.dart';
import 'stamper.dart';

/// Which leaves are turned, and how far.
@immutable
class BookPose {
  const BookPose({required this.from, required this.to, required this.t, this.pulled = 0});

  const BookPose.at(int page) : this(from: page, to: page, t: 0);

  /// Leaves before [from] lie on the left, leaves from [to] on lie on the
  /// right, and the ones between are on their way: all at [t] 0 are still on
  /// the right, all at 1 have arrived on the left.
  final int from, to;
  final double t;

  /// Which corner leads, -1 for the top and 1 for the bottom.
  final double pulled;

  /// Leaves follow each other like a riffled deck.
  static const _gap = .34;

  bool get isResting => from == to || t <= 0 || t >= 1;

  /// The page on top of the right side once everything has come to rest.
  int get page => from == to ? from : (t >= .5 ? to : from);

  double turnOf(int leaf) {
    if (leaf < from) return 1;
    if (leaf >= to) return 0;
    final count = to - from;
    final all = (count - 1) * _gap + 1;
    return (t * all - (leaf - from) * _gap).clamp(0.0, 1.0);
  }
}

/// Keeps leaves that are on the move as pictures the mesh can bend.
class LeafImages {
  LeafImages({required this.density});

  final double density;
  final _images = <BookLeaf, (ui.Image, ui.Image)>{};

  /// Empty border around each picture, so its edge is blended.
  static const margin = 1.5;

  (ui.Image, ui.Image) of(BookLeaf leaf) =>
      _images.putIfAbsent(leaf, () => (_flat(leaf.front, leaf.size), _flat(leaf.back, leaf.size)));

  ui.Image _flat(ui.Picture picture, Size size) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..scale(density)
      ..translate(margin, margin)
      ..drawPicture(picture);
    final framed = recorder.endRecording();
    final image = framed.toImageSync(
      ((size.width + margin * 2) * density).ceil(),
      ((size.height + margin * 2) * density).ceil(),
    );
    framed.dispose();
    return image;
  }

  void clear() {
    for (final (front, back) in _images.values) {
      front.dispose();
      back.dispose();
    }
    _images.clear();
  }
}

/// The open book: what lies left, what lies right, and the leaves in between.
class BookPainter extends CustomPainter {
  BookPainter({
    required this.leaves,
    required this.images,
    required this.pose,
    required this.strike,
    required this.struck,
    required this.spine,
    required this.openSpine,
    required this.page,
    required this.night,
  }) : super(repaint: Listenable.merge([pose, strike]));

  final List<BookLeaf> leaves;
  final LeafImages images;
  final ValueListenable<BookPose> pose;
  final Animation<double> strike;

  /// The stamp that is being struck.
  final PlacedStamp? struck;

  /// Top of the spine, of the shut book and of the open one.
  final Offset spine, openSpine;
  final Size page;
  final bool night;

  static const _lip = BookPages.coverLip;

  Offset _home(BookLeaf leaf) => leaf.isStiff ? const Offset(0, -_lip) : Offset.zero;

  @override
  void paint(Canvas canvas, Size size) {
    final now = pose.value;
    final shake = Strike.shakeAt(struck == null ? 0 : strike.value);
    final top = Offset.lerp(spine, openSpine, now.turnOf(0))!;
    final centre = top + page.center(Offset.zero) + shake.shift;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(shake.turn)
      ..scale(shake.scale)
      ..translate(-page.width / 2, -page.height / 2);

    final onLeft = [
      for (var i = 0; i < leaves.length; i++)
        if (now.turnOf(i) >= 1) i,
    ];
    final onRight = [
      for (var i = 0; i < leaves.length; i++)
        if (now.turnOf(i) <= 0) i,
    ];
    final moving = [
      for (var i = 0; i < leaves.length; i++)
        if (now.turnOf(i) case final t when t > 0 && t < 1) i,
    ];

    final isOpen = onLeft.isNotEmpty || moving.isNotEmpty;
    _board(canvas, onRight.length, isOpen: isOpen);
    if (onLeft.isNotEmpty) _left(canvas, onLeft);
    if (onRight.isNotEmpty) {
      final leaf = leaves[onRight.first];
      canvas
        ..save()
        ..translate(_home(leaf).dx, _home(leaf).dy)
        ..drawPicture(leaf.front)
        ..restore();
      if (struck case final stamp?
          when leaf.stamps.contains(stamp) && Strike.hasHit(strike.value)) {
        stamp.within(canvas, () => stamp.art.paint(canvas, wet: Strike.wetAt(strike.value)));
      }
    }

    // On the right the next one to turn is on top, on the left the last one.
    final rising = [
      for (final i in moving.reversed)
        if (now.turnOf(i) < .5) i,
    ];
    final falling = [
      for (final i in moving)
        if (now.turnOf(i) >= .5) i,
    ];
    for (final i in [...rising, ...falling]) {
      _bent(canvas, leaves[i], now.turnOf(i), now.pulled);
    }
    if (struck case final stamp? when strike.value > 0 && strike.value < 1) {
      stamp.within(
        canvas,
        () => paintStamper(
          canvas,
          stamp.art.style,
          height: Strike.heightAt(strike.value),
          opacity: Strike.stamperOpacityAt(strike.value),
        ),
      );
    }
    canvas.restore();
  }

  /// The back board, and the edges of the paper that is still to come.
  void _board(Canvas canvas, int left, {required bool isOpen}) {
    final board = RRect.fromRectAndCorners(
      Rect.fromLTRB(isOpen ? -_lip : 0, -_lip, page.width + _lip, page.height + _lip),
      topRight: const Radius.circular(17),
      bottomRight: const Radius.circular(17),
      topLeft: const Radius.circular(3),
      bottomLeft: const Radius.circular(3),
    );
    canvas
      ..drawRRect(
        board.shift(const Offset(2, 7)),
        Paint()
          ..color = const Color(0xFF08131A).withValues(alpha: night ? .55 : .22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
      )
      ..drawRRect(board, Paint()..color = BookPaint.coverEdge);
    final sheets = math.min(4, left);
    for (var i = sheets; i > 0; i--) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(0, 1.1 * i, page.width + .9 * i, page.height + 1.0 * i),
          topRight: const Radius.circular(15),
          bottomRight: const Radius.circular(15),
        ),
        Paint()..color = i.isEven ? BookPaint.edge : BookPaint.paper,
      );
    }
  }

  void _left(Canvas canvas, List<int> turned) {
    final cover = leaves.first;
    canvas
      ..save()
      ..translate(-cover.size.width, _home(cover).dy)
      ..drawPicture(cover.back)
      ..restore();
    if (turned.length > 1) {
      final leaf = leaves[turned.last];
      canvas
        ..save()
        ..translate(-leaf.size.width, 0)
        ..drawPicture(leaf.back)
        ..restore();
    }
  }

  void _bent(Canvas canvas, BookLeaf leaf, double t, double pulled) {
    final home = _home(leaf);
    canvas
      ..save()
      ..translate(home.dx, home.dy);
    final sheet = BentPage(
      size: leaf.size,
      view: Offset(page.width / 2, page.height / 2) - home,
      stiffness: leaf.isStiff ? 1 : 0,
    ).sheetAt(t, pulled: pulled);
    final lift = math.sin(t * math.pi);
    canvas.drawPath(
      sheet.outline.shift(Offset(10 * lift, 12 * lift)),
      Paint()
        ..color = const Color(0xFF1E160A).withValues(alpha: .30 * math.sqrt(lift))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + 14 * lift),
    );
    final (front, back) = images.of(leaf);
    sheet.paint(
      canvas,
      front: front,
      back: back,
      density: images.density,
      margin: LeafImages.margin,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(BookPainter old) =>
      old.leaves != leaves ||
      old.struck != struck ||
      old.spine != spine ||
      old.openSpine != openSpine ||
      old.page != page ||
      old.night != night;
}
