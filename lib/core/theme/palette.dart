import 'package:material_ui/material_ui.dart';

import '../../domain/role.dart';

/// The app's colours.
///
/// The interface itself is quiet: snow, ink and one yellow, the yellow of a
/// highway milestone and of first light. Everything else that is colourful
/// comes from the scenery.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.night,
    required this.ground,
    required this.surface,
    required this.sunken,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.line,
    required this.sun,
    required this.onSun,
    required this.sunInk,
    required this.sunWash,
    required this.danger,
    required this.dangerWash,
    required this.good,
    required this.goodWash,
    required this.info,
    required this.infoWash,
    required this.warn,
    required this.warnWash,
  });

  final bool night;

  /// Behind everything.
  final Color ground;

  /// Cards, sheets and bars.
  final Color surface;

  /// Wells: inputs, tracks, quiet fills.
  final Color sunken;

  final Color ink;

  /// Secondary text. Passes 4.5:1 on [ground] and [surface].
  final Color inkSoft;

  /// Hints, disabled text, axis labels. Not for anything people must read.
  final Color inkFaint;

  final Color line;

  /// The one action colour. Always carries [onSun] text.
  final Color sun;
  final Color onSun;

  /// [sun] darkened enough to be read as text or a thin icon.
  final Color sunInk;
  final Color sunWash;

  final Color danger;
  final Color dangerWash;
  final Color good;
  final Color goodWash;
  final Color info;
  final Color infoWash;
  final Color warn;
  final Color warnWash;

  /// Signal red for calling help, the same by day and by night, so that it is
  /// known at a glance. Always carries white letters.
  static const sos = Color(0xFFC21E3A);

  static const day = Palette(
    night: false,
    ground: Color(0xFFF2F5F7),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFE6ECF0),
    ink: Color(0xFF0E1D26),
    inkSoft: Color(0xFF485B67),
    inkFaint: Color(0xFF7E8F9A),
    line: Color(0xFFD8E0E5),
    sun: Color(0xFFFFC426),
    onSun: Color(0xFF1C1500),
    sunInk: Color(0xFF8A5B00),
    sunWash: Color(0xFFFFF1C9),
    danger: Color(0xFFC21E3A),
    dangerWash: Color(0xFFFBE3E6),
    good: Color(0xFF1B7347),
    goodWash: Color(0xFFDDF1E5),
    info: Color(0xFF1B5FA3),
    infoWash: Color(0xFFDEEBF8),
    warn: Color(0xFFA8500F),
    warnWash: Color(0xFFFCE8D8),
  );

  static const dark = Palette(
    night: true,
    ground: Color(0xFF0A131A),
    surface: Color(0xFF13202A),
    sunken: Color(0xFF1C2C38),
    ink: Color(0xFFEDF3F6),
    inkSoft: Color(0xFFA6B8C3),
    inkFaint: Color(0xFF728593),
    line: Color(0xFF263845),
    sun: Color(0xFFFFC93A),
    onSun: Color(0xFF1C1500),
    sunInk: Color(0xFFFFD166),
    sunWash: Color(0xFF3A2F10),
    danger: Color(0xFFFF7085),
    dangerWash: Color(0xFF3D1720),
    good: Color(0xFF6BCB94),
    goodWash: Color(0xFF12352A),
    info: Color(0xFF85BBF0),
    infoWash: Color(0xFF142F48),
    warn: Color(0xFFF7A868),
    warnWash: Color(0xFF3B2414),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      night: t < .5 ? night : other.night,
      ground: mix(ground, other.ground),
      surface: mix(surface, other.surface),
      sunken: mix(sunken, other.sunken),
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      inkFaint: mix(inkFaint, other.inkFaint),
      line: mix(line, other.line),
      sun: mix(sun, other.sun),
      onSun: mix(onSun, other.onSun),
      sunInk: mix(sunInk, other.sunInk),
      sunWash: mix(sunWash, other.sunWash),
      danger: mix(danger, other.danger),
      dangerWash: mix(dangerWash, other.dangerWash),
      good: mix(good, other.good),
      goodWash: mix(goodWash, other.goodWash),
      info: mix(info, other.info),
      infoWash: mix(infoWash, other.infoWash),
      warn: mix(warn, other.warn),
      warnWash: mix(warnWash, other.warnWash),
    );
  }
}

/// On Indian roads the cap of a milestone tells you what road you are on:
/// yellow for a national highway, green for a state one, orange for a village
/// road. Here the cap tells you who you are.
extension RoleCap on Role {
  Color get cap => switch (this) {
    Role.explorer => const Color(0xFFF07F37),
    Role.member => const Color(0xFFFFC426),
    Role.leader => const Color(0xFF2E9160),
    Role.organiser => const Color(0xFF2F73BD),
    Role.admin => const Color(0xFF1B2A35),
  };

  Color get onCap => switch (this) {
    Role.explorer || Role.member => const Color(0xFF1C1500),
    _ => const Color(0xFFFFFFFF),
  };
}

extension PaletteOf on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}
