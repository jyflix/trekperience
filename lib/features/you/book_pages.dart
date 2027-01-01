import 'dart:math' as math;
import 'dart:ui' as ui show Picture, PictureRecorder;

import 'package:material_ui/material_ui.dart';

import '../../common/passport_paper.dart';
import '../../common/stamp_art.dart';
import '../../common/stamp_style.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/trail_mark.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// A stamp and its place on a page.
class PlacedStamp {
  const PlacedStamp({required this.stamp, required this.art, required this.area});

  final Stamp stamp;
  final StampArt art;
  final Rect area;

  /// Runs [draw] with the canvas set to this stamp's own tilted 200 x 200 box.
  void within(Canvas canvas, VoidCallback draw) {
    canvas
      ..save()
      ..translate(area.center.dx, area.center.dy)
      ..rotate(art.style.tilt)
      ..scale(area.width / StampStyle.box.width)
      ..translate(-100, -100);
    draw();
    canvas.restore();
  }
}

/// A trek they have booked, pencilled in where its stamp will go.
typedef Awaited = ({Trek trek, DateTime start});

/// One leaf of the passport. The front is what you read, the back is what you
/// see of it once it is turned.
class BookLeaf {
  BookLeaf({
    required this.title,
    required this.spoken,
    required this.size,
    required void Function(Canvas canvas) front,
    required void Function(Canvas canvas) back,
    this.stamps = const [],
    this.isStiff = false,
  }) : front = _record(front),
       back = _record(back);

  /// What the page is called between the buttons.
  final String title;

  /// Everything on it, for people who hear it.
  final String spoken;
  final Size size;
  final ui.Picture front, back;
  final List<PlacedStamp> stamps;
  final bool isStiff;

  void dispose() {
    front.dispose();
    back.dispose();
  }

  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }
}

/// Lays out and draws the leaves of someone's passport.
class BookPages {
  const BookPages({
    required this.size,
    required this.me,
    required this.passport,
    required this.feet,
  });

  /// Of a page. The cover sticks out a little.
  final Size size;
  final AppUser me;
  final Passport passport;
  final bool feet;

  static const coverLip = 5.0;
  static const perPage = 4;

  /// Where stamps go on a page, as shares of its width. Loose, like a clerk in
  /// a hurry.
  static const _spots = [
    Offset(.285, .275),
    Offset(.705, .425),
    Offset(.295, .745),
    Offset(.705, .935),
  ];

  RRect _shape(Rect rect, [double corner = 15]) => RRect.fromRectAndCorners(
    rect,
    topRight: Radius.circular(corner),
    bottomRight: Radius.circular(corner),
    topLeft: const Radius.circular(3),
    bottomLeft: const Radius.circular(3),
  );

  Rect spot(int i) => Rect.fromCenter(
    center: _spots[i] * size.width,
    width: size.width * .475,
    height: size.width * .475,
  );

  BookLeaf cover() {
    final full = Size(size.width + coverLip, size.height + coverLip * 2);
    return BookLeaf(
      title: 'Cover',
      spoken: 'Your trek passport, closed.',
      size: full,
      isStiff: true,
      front: (canvas) => _cover(canvas, full),
      back: (canvas) {
        final area = Offset.zero & full;
        canvas
          ..drawRRect(_mirrored(_shape(area, 17), full), Paint()..color = BookPaint.cover)
          ..save()
          ..clipRRect(_mirrored(_shape(area.deflate(coverLip)), full));
        paintPaper(canvas, area.deflate(coverLip), seed: 31, paper: BookPaint.endpaper);
        canvas.restore();
        _gutter(canvas, full, isBack: true);
      },
    );
  }

  /// Who it belongs to.
  BookLeaf holder() => _paper(
    title: 'Yours',
    spoken:
        '${me.name}. ${[for (final (what, value) in _facts) '$what: $value'].join('. ')}. '
        'A keepsake from Trekperience, not a travel document.',
    seed: 2,
    draw: _holder,
  );

  BookLeaf stamps(
    List<PlacedStamp> stamps, {
    required int number,
    required Set<String> fresh,
    Awaited? awaited,
  }) => _paper(
    title: number == 1 ? 'Stamps' : 'Stamps, page $number',
    spoken: [
      for (final placed in stamps)
        '${placed.art.trek.name}, ${Format.altitude(placed.art.trek.high.altitudeM, feet: feet)}, '
            '${Format.date(placed.stamp.date)}',
      if (awaited != null)
        'Room for ${awaited.trek.name}, which starts ${Format.date(awaited.start)}',
      if (stamps.isEmpty && awaited == null) 'Room for the next one',
    ].join('. '),
    seed: 4 + number,
    stamps: stamps,
    draw: (canvas) {
      for (final placed in stamps) {
        final isFresh = fresh.contains(placed.stamp.trekId);
        placed.within(
          canvas,
          () => isFresh ? pencilStamp(canvas, placed.art.style) : placed.art.paint(canvas),
        );
      }
      if (awaited != null) _await(canvas, awaited, spot(stamps.length));
      if (stamps.isEmpty && awaited == null) {
        _words(
          canvas,
          'Room for the next one',
          Type.body.copyWith(color: BookPaint.inkSoft),
          Offset(size.width / 2, size.height * .46),
        );
      }
      _words(
        canvas,
        '$number',
        Type.figure(13, weight: 560).copyWith(color: BookPaint.inkSoft),
        Offset(size.width - 24, size.height - 26),
      );
    },
  );

  /// The first page of someone who has not finished a trek yet.
  BookLeaf blank() => _paper(
    title: 'Your first page',
    spoken: 'Your first stamp goes here. Every trek you finish leaves one.',
    seed: 5,
    draw: (canvas) {
      final w = size.width;
      final stone = Rect.fromCenter(
        center: Offset(w / 2, size.height * .42),
        width: w * .5,
        height: w * .62,
      );
      pencilAround(canvas, const StoneBorder(foot: 12).getOuterPath(stone), width: 2);
      _words(
        canvas,
        'Your first\nstamp goes here',
        Type.heading.copyWith(color: BookPaint.ink, fontSize: w * .058),
        stone.center + Offset(0, w * .03),
      );
      _words(
        canvas,
        'Every trek you finish leaves one.',
        Type.body.copyWith(color: BookPaint.inkSoft, fontSize: w * .046),
        Offset(w / 2, stone.bottom + w * .15),
      );
    },
  );

  List<(String, String)> get _facts {
    final totals = passport.totals;
    return [
      ('Home', me.city.isEmpty ? 'Not given' : me.city),
      ('Level', Level.fromXp(me.xp).name),
      ('Since', Format.date(me.joined)),
      ('Stamps', Format.count(passport.stamps.length)),
      if (totals.highestM > 0) ('Highest', Format.altitude(totals.highestM, feet: feet)),
      if (totals.km > 0) ('On foot', Format.km(totals.km.round())),
    ];
  }

  void _holder(Canvas canvas) {
    final w = size.width, left = w * .1;
    // Everything on this page is as large as the page allows.
    final unit = w / 334;
    _mark(canvas, Rect.fromLTWH(left, 40 * unit, 92 * unit, 120 * unit));
    final name = _lay(
      me.name,
      Type.display
          .vary(weight: 720, width: 92)
          .copyWith(color: BookPaint.ink, fontSize: 27 * unit, height: 1.12),
      width: w * .48,
      lines: 3,
    );
    name.paint(canvas, Offset(left + 112 * unit, 100 * unit - name.height / 2));
    name.dispose();

    var y = 196 * unit;
    final rule = Paint()
      ..color = BookPaint.ink.withValues(alpha: .16)
      ..strokeWidth = 1;
    for (final (what, value) in _facts) {
      final label = _lay(
        what,
        Type.small.copyWith(color: BookPaint.inkSoft, fontSize: 13.5 * unit),
      );
      final figure = _lay(
        value,
        Type.figure(18 * unit, weight: 640, width: 92).copyWith(color: BookPaint.ink),
        width: w * .52,
      );
      for (final (text, x) in [(label, left), (figure, w * .36)]) {
        final rise = text.computeDistanceToActualBaseline(TextBaseline.alphabetic);
        text.paint(canvas, Offset(x, y + 17 * unit - rise));
      }
      y += 30 * unit;
      canvas.drawLine(Offset(left, y - 5 * unit), Offset(w * .9, y - 5 * unit), rule);
      label.dispose();
      figure.dispose();
    }
    final note = _lay(
      'A keepsake from Trekperience, not a travel document.',
      Type.caption.copyWith(color: BookPaint.inkSoft, fontSize: 11.5 * unit),
      width: w * .8,
      lines: 2,
    );
    note.paint(canvas, Offset(left, size.height - 34 * unit - note.height / 2));
    note.dispose();
  }

  /// A milestone with their initials, where a passport has a photograph.
  void _mark(Canvas canvas, Rect area) {
    final stone = StoneBorder(foot: area.width * .06).getOuterPath(area);
    canvas
      ..save()
      ..clipPath(stone)
      ..drawRect(area, Paint()..color = StonePaint.white)
      ..drawRect(
        Rect.fromLTWH(area.left, area.top, area.width, area.height * .4),
        Paint()..color = me.role.cap,
      )
      ..restore()
      ..drawPath(
        stone,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = BookPaint.ink.withValues(alpha: .4),
      );
    _words(
      canvas,
      me.role.label,
      Type.caption.copyWith(color: me.role.onCap, fontSize: area.width * .135),
      Offset(area.center.dx, area.top + area.height * .25),
    );
    _words(
      canvas,
      me.initials,
      Type.figure(area.width * .44, weight: 740, width: 96).copyWith(color: StonePaint.ink),
      Offset(area.center.dx, area.top + area.height * .68),
    );
  }

  void _await(Canvas canvas, Awaited awaited, Rect area) {
    final style = StampStyle.of(awaited.trek);
    canvas
      ..save()
      ..translate(area.center.dx, area.center.dy)
      ..rotate(style.tilt)
      ..scale(area.width / StampStyle.box.width)
      ..translate(-100, -100);
    pencilStamp(canvas, style);
    canvas.restore();
    _words(
      canvas,
      '${awaited.trek.name}\n${Format.date(awaited.start)}',
      Type.caption
          .vary(weight: 620)
          .copyWith(color: BookPaint.inkSoft, fontSize: area.width * .088, height: 1.35),
      area.center,
      width: area.width * .66,
    );
  }

  BookLeaf _paper({
    required String title,
    required String spoken,
    required int seed,
    required void Function(Canvas canvas) draw,
    List<PlacedStamp> stamps = const [],
  }) {
    final area = Offset.zero & size;
    return BookLeaf(
      title: title,
      spoken: spoken,
      size: size,
      stamps: stamps,
      front: (canvas) {
        canvas
          ..save()
          ..clipRRect(_shape(area));
        paintPaper(canvas, area, seed: seed);
        draw(canvas);
        canvas.restore();
        _gutter(canvas, size);
      },
      back: (canvas) {
        canvas
          ..save()
          ..clipRRect(_mirrored(_shape(area), size));
        paintPaper(canvas, area, seed: seed + 50);
        // Ink shows through thin paper, the wrong way round.
        canvas
          ..saveLayer(area, Paint()..color = Colors.black.withValues(alpha: .07))
          ..translate(size.width, 0)
          ..scale(-1, 1);
        for (final placed in stamps) {
          placed.within(canvas, () => placed.art.paint(canvas));
        }
        canvas
          ..restore()
          ..restore();
        _gutter(canvas, size, isBack: true);
      },
    );
  }

  /// The paper bends down into the spine.
  void _gutter(Canvas canvas, Size size, {bool isBack = false}) {
    final width = size.width * .11;
    final area = isBack
        ? Rect.fromLTWH(size.width - width, 0, width, size.height)
        : Rect.fromLTWH(0, 0, width, size.height);
    canvas.drawRect(
      area.deflate(.5),
      Paint()
        ..shader = LinearGradient(
          begin: isBack ? Alignment.centerRight : Alignment.centerLeft,
          end: isBack ? Alignment.centerLeft : Alignment.centerRight,
          colors: [
            const Color(0xFF5B4B2C).withValues(alpha: .40),
            const Color(0xFF5B4B2C).withValues(alpha: .10),
            const Color(0xFF5B4B2C).withValues(alpha: 0),
          ],
          stops: const [0, .45, 1],
        ).createShader(area),
    );
  }

  void _cover(Canvas canvas, Size full) {
    final area = Offset.zero & full;
    final w = full.width;
    canvas
      ..save()
      ..clipRRect(_shape(area, 17))
      ..drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E3D4F), BookPaint.cover, Color(0xFF10252F)],
            stops: [0, .45, 1],
          ).createShader(area),
      );
    _grain(canvas, area);
    // The crease it opens along.
    for (final (x, color) in const [(15.0, Color(0x55000000)), (16.6, Color(0x22FFFFFF))]) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, full.height),
        Paint()
          ..color = color
          ..strokeWidth = 1.6,
      );
    }
    canvas.restore();

    final markHeight = w * .44;
    final markWidth = markHeight * TrailMark.aspect;
    final centre = w / 2 + 7;
    canvas
      ..save()
      ..translate(centre - markWidth / 2, full.height * .2);
    const TrailMarkPainter(
      sky: BookPaint.foil,
      trail: BookPaint.foil,
      snow: BookPaint.cover,
    ).paint(canvas, Size(markWidth, markHeight));
    canvas
      ..scale(markHeight / TrailMarkPainter.box.height)
      ..drawPath(
        TrailMarkPainter.stone(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = BookPaint.foil,
      )
      ..restore();
    _words(
      canvas,
      'Trek passport',
      Type.display
          .vary(weight: 660, width: 108)
          .copyWith(color: BookPaint.foil, fontSize: w * .088),
      Offset(centre, full.height * .2 + markHeight + w * .17),
    );
    _words(
      canvas,
      'ट्रेक पासपोर्ट',
      Type.hindi(w * .062, weight: 540).copyWith(color: BookPaint.foil),
      Offset(centre, full.height * .2 + markHeight + w * .285),
    );
  }

  /// Book cloth is never one flat colour.
  void _grain(Canvas canvas, Rect area) {
    final random = math.Random(11);
    final thread = Paint()..strokeWidth = 1;
    for (var i = 0; i < 420; i++) {
      final x = random.nextDouble() * area.width, y = random.nextDouble() * area.height;
      final isAcross = i.isEven;
      final length = lerp(3, 12, random.nextDouble());
      canvas.drawLine(
        Offset(x, y),
        Offset(x + (isAcross ? length : 0), y + (isAcross ? 0 : length)),
        thread
          ..color = (i % 3 == 0 ? Colors.white : Colors.black).withValues(
            alpha: i % 3 == 0 ? .035 : .09,
          ),
      );
    }
  }

  static RRect _mirrored(RRect shape, Size size) => RRect.fromLTRBAndCorners(
    size.width - shape.right,
    shape.top,
    size.width - shape.left,
    shape.bottom,
    topLeft: shape.trRadius,
    bottomLeft: shape.brRadius,
    topRight: shape.tlRadius,
    bottomRight: shape.blRadius,
  );

  static void _words(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset centre, {
    double width = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    painter
      ..paint(canvas, centre - Offset(painter.width / 2, painter.height / 2))
      ..dispose();
  }

  static TextPainter _lay(
    String text,
    TextStyle style, {
    double width = double.infinity,
    int lines = 1,
  }) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: lines,
    ellipsis: '…',
  )..layout(maxWidth: width);
}
