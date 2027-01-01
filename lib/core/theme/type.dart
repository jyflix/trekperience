import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// One variable family, used by width.
///
/// Wide for places and titles, normal for reading, narrow for numbers, the way
/// a road sign squeezes a distance into a small plate. Because width and weight
/// are axes, they can be animated like any other value.
abstract final class Type {
  static const family = 'Anek';
  static const devanagari = 'AnekDevanagari';
  static const _fallback = [devanagari];

  static TextStyle _style(
    double size, {
    required double weight,
    double width = 100,
    double height = 1.3,
    double tracking = 0,
    bool tabular = false,
  }) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: _fallback,
    fontSize: size,
    height: height,
    letterSpacing: tracking,
    leadingDistribution: TextLeadingDistribution.even,
    // The engine turns a weight into the same axis. Given as one, it makes way
    // for a phone that is set to bold text; a variation would not.
    fontWeight: FontWeight(weight.round()),
    fontVariations: [FontVariation('wdth', width)],
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );

  /// Arrival moments only: one per screen at most.
  static final hero = _style(40, weight: 720, width: 116, height: 1.02, tracking: -.8);

  /// Screen titles.
  static final display = _style(30, weight: 700, width: 112, height: 1.06, tracking: -.5);

  /// Section and card titles.
  static final title = _style(21, weight: 660, width: 106, height: 1.15, tracking: -.2);

  static final heading = _style(17, weight: 640, width: 102, height: 1.25);
  static final body = _style(16, weight: 420, height: 1.42);
  static final bodyStrong = _style(16, weight: 620, height: 1.42);
  static final label = _style(15, weight: 620, height: 1.2);
  static final small = _style(13.5, weight: 440, height: 1.36);
  static final smallStrong = _style(13.5, weight: 620, height: 1.3);

  /// Chips, axis labels, captions under numbers. The smallest text allowed.
  static final caption = _style(12, weight: 560, height: 1.2, tracking: .1);

  /// Numbers people look at first: altitude, distance, price.
  static TextStyle figure(double size, {double weight = 640, double width = 78}) =>
      _style(size, weight: weight, width: width, height: 1, tracking: -size * .008, tabular: true);

  /// Place names in Devanagari, as on a milestone.
  static TextStyle hindi(double size, {double weight = 560}) => TextStyle(
    fontFamily: devanagari,
    fontFamilyFallback: const [family],
    fontSize: size,
    height: 1.3,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: FontWeight(weight.round()),
  );

  static TextTheme textTheme(Color ink, Color soft) => TextTheme(
    displayLarge: hero.copyWith(color: ink),
    displayMedium: hero.copyWith(color: ink),
    displaySmall: display.copyWith(color: ink),
    headlineLarge: display.copyWith(color: ink),
    headlineMedium: display.copyWith(color: ink),
    headlineSmall: title.copyWith(color: ink),
    titleLarge: title.copyWith(color: ink),
    titleMedium: heading.copyWith(color: ink),
    titleSmall: label.copyWith(color: ink),
    bodyLarge: body.copyWith(color: ink),
    bodyMedium: body.copyWith(color: ink),
    bodySmall: small.copyWith(color: soft),
    labelLarge: label.copyWith(color: ink),
    labelMedium: smallStrong.copyWith(color: ink),
    labelSmall: caption.copyWith(color: soft),
  );
}

/// Whether letters are so large that a tag or a price no longer fits beside a
/// name on a phone, and has to go below it.
bool hasLargeLetters(BuildContext context) => MediaQuery.textScalerOf(context).scale(16) > 23;

extension Inked on TextStyle {
  /// `Type.title.ink(context)` paints text in the primary ink.
  TextStyle ink(BuildContext context) => copyWith(color: context.palette.ink);
  TextStyle soft(BuildContext context) => copyWith(color: context.palette.inkSoft);
  TextStyle faint(BuildContext context) => copyWith(color: context.palette.inkFaint);
  TextStyle tint(Color color) => copyWith(color: color);

  /// Moves along the variable axes.
  TextStyle vary({double? weight, double? width}) => copyWith(
    fontWeight: weight == null ? null : FontWeight(weight.round()),
    fontVariations: width == null ? null : [FontVariation('wdth', width)],
  );

  /// Bold where the phone asks for bold text. A [Text] sees to that by itself;
  /// whatever measures words beforehand has to ask.
  TextStyle asThePhoneHasIt(BuildContext context) =>
      MediaQuery.boldTextOf(context) ? copyWith(fontWeight: FontWeight.bold) : this;

  /// Whether [words] stand on one line of [room]. For a hint, which is cut off
  /// without a word when they do not.
  bool fitsOnALine(BuildContext context, String words, double room) {
    final painter = TextPainter(
      text: TextSpan(text: words, style: asThePhoneHasIt(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= room;
    painter.dispose();
    return fits;
  }
}
