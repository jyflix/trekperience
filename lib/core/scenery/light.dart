import 'dart:math' as math;
import 'dart:ui';

import 'noise.dart';
import 'scene_spec.dart';

/// The light at a moment of the day.
///
/// A scene stores only what things are made of. This decides what colour they
/// look: direct light warms the lit faces, ambient light cools the shaded
/// ones, and distance fades both towards the haze on the horizon. That is why
/// any scene can be shown at any hour and still hold together.
class Light {
  const Light._({
    required this.hour,
    required this.skyTop,
    required this.skyMid,
    required this.skyLow,
    required this.direct,
    required this.ambient,
    required this.haze,
    required this.night,
    this._breath = 0,
  });

  final double hour;
  final Color skyTop;
  final Color skyMid;
  final Color skyLow;
  final Color direct;
  final Color ambient;
  final Color haze;

  /// 0 in daylight, 1 in full dark.
  final double night;

  /// How much of its own colour it breathes over what it falls on.
  final double _breath;

  static const _sunrise = 5.9, _sunset = 18.3;

  /// Progress of the sun from east (0) to west (1). Outside 0-1 it is down.
  double get sunTravel => (hour - _sunrise) / (_sunset - _sunrise);

  bool get sunUp => sunTravel > -.06 && sunTravel < 1.06;

  /// Progress of the moon, which crosses while the sun is away.
  double get moonTravel {
    final h = hour < 12 ? hour + 24 : hour;
    return (h - 18.6) / 11.2;
  }

  /// -1 when light comes from the left edge, 1 from the right.
  double get side {
    if (sunUp) return lerp(-1, 1, clamp01(sunTravel));
    return lerp(-1, 1, clamp01(moonTravel));
  }

  /// Whether white text reads better than ink over the upper sky.
  bool get wantsWhiteText => Color.lerp(skyTop, skyMid, .5)!.computeLuminance() < .36;

  static Light at(double hour, [Air air = Air.clear]) {
    final h = hour % 24;
    var i = 0;
    while (i < _keys.length - 2 && _keys[i + 1].$1 <= h) {
      i++;
    }
    final a = _keys[i], b = _keys[i + 1];
    final t = smoothstep(0, 1, (h - a.$1) / (b.$1 - a.$1));
    Color mix(int x, int y) => Color.lerp(Color(0xFF000000 | x), Color(0xFF000000 | y), t)!;

    var light = Light._(
      hour: h,
      skyTop: mix(a.$2, b.$2),
      skyMid: mix(a.$3, b.$3),
      skyLow: mix(a.$4, b.$4),
      direct: mix(a.$5, b.$5),
      ambient: mix(a.$6, b.$6),
      haze: mix(a.$7, b.$7),
      night: lerp(a.$8, b.$8, t),
    );

    // Weather greys the sky and flattens the contrast between faces.
    final overcast = switch (air) {
      Air.clear => 0.0,
      Air.cloud => .22,
      Air.mist => .5,
      Air.snow => .55,
      Air.rain => .72,
    };
    if (overcast > 0) light = light._overcast(overcast, rain: air == Air.rain);
    return light;
  }

  Light _overcast(double k, {required bool rain}) {
    final lum = .25 + .75 * (1 - night);
    final grey = rain
        ? Color.from(alpha: 1, red: .46 * lum, green: .55 * lum, blue: .60 * lum)
        : Color.from(alpha: 1, red: .76 * lum, green: .81 * lum, blue: .86 * lum);
    Color m(Color c, double amount) => Color.lerp(c, grey, amount)!;
    return Light._(
      hour: hour,
      skyTop: m(skyTop, k * .85),
      skyMid: m(skyMid, k * .9),
      skyLow: m(skyLow, k * .8),
      direct: m(direct, k * .7),
      ambient: m(ambient, k * .5),
      haze: m(haze, k * .85),
      night: night,
    );
  }

  /// The same light with a last breath of its colour over everything, which
  /// ties the sheets of a scene together.
  Light get tied {
    final by = .10 + .08 * night;
    return Light._(
      hour: hour,
      skyTop: _tie(skyTop, by),
      skyMid: _tie(skyMid, by),
      skyLow: _tie(skyLow, by),
      direct: direct,
      ambient: ambient,
      haze: _tie(haze, by),
      night: night,
      breath: by,
    );
  }

  /// Soft light, as painters know it: bright light lifts a colour, dim light
  /// deepens it, and neither touches white or black.
  Color _tie(Color c, double by) {
    double ch(double under, double light) {
      if (light <= .5) return under - (1 - 2 * light) * under * (1 - under) * by;
      final lifted = under <= .25 ? ((16 * under - 12) * under + 4) * under : math.sqrt(under);
      return under + (2 * light - 1) * (lifted - under) * by;
    }

    return Color.from(
      alpha: c.a,
      red: ch(c.r, direct.r),
      green: ch(c.g, direct.g),
      blue: ch(c.b, direct.b),
    );
  }

  /// A lit face of [material], [depth] 0 (near) to 1 (on the horizon).
  Color lit(Color material, [double depth = 0]) => _shade(material, .82, .36, depth);

  /// A face turned away from the light.
  Color shaded(Color material, [double depth = 0]) => _shade(material, .12, .72, depth);

  /// Halfway between the two, for things without clear faces.
  Color flat(Color material, [double depth = 0]) => _shade(material, .48, .52, depth);

  Color _shade(Color m, double d, double a, double depth) {
    double ch(double mat, double dir, double amb) => clamp01(mat * (dir * d + amb * a));
    final c = Color.from(
      alpha: 1,
      red: ch(m.r, direct.r, ambient.r),
      green: ch(m.g, direct.g, ambient.g),
      blue: ch(m.b, direct.b, ambient.b),
    );
    return Color.lerp(_breath == 0 ? c : _tie(c, _breath), haze, depth * .82)!;
  }

  /// Where the sun (or moon) hangs in a sky of [size] whose horizon is at [horizon].
  Offset body(Size size, double horizon, {required bool sun}) {
    final t = sun ? sunTravel : moonTravel;
    final x = lerp(.10, .90, t) * size.width;
    final lift = math.sin(clamp01(t) * math.pi);
    final dip = t < 0 ? -t : (t > 1 ? t - 1 : 0.0);
    return Offset(x, horizon - lift * horizon * .80 + dip * horizon * 1.6 + horizon * .02);
  }

  // hour, sky top, sky middle, sky low, direct, ambient, haze, night
  static const _keys = <(double, int, int, int, int, int, int, double)>[
    (0, 0x060C20, 0x0D1C3E, 0x1D3359, 0x8296C6, 0x34466F, 0x1E3054, 1),
    (4.3, 0x0A1433, 0x1D2B58, 0x3A4478, 0x8A93C8, 0x414E7E, 0x333F6E, 1),
    (5.3, 0x1B2F66, 0x5D5C92, 0xD98F92, 0xD9A3B4, 0x6E6E9C, 0x9C7C9B, .45),
    (6.2, 0x2F5FA6, 0xC79AAE, 0xFFC38F, 0xFFB98C, 0x9D93B4, 0xE6B3A4, .05),
    (7.4, 0x3B7FC9, 0xA6C7E2, 0xFFE3BC, 0xFFE0B4, 0xB4BED4, 0xE9D6CB, 0),
    (10, 0x2C7BCB, 0x79B9EA, 0xD5ECF5, 0xFFF7E4, 0xBFD0E4, 0xCFE2ED, 0),
    (14, 0x2E7AC6, 0x82BCE8, 0xDDEBEA, 0xFFF4D6, 0xC1CEE0, 0xD5E0E2, 0),
    (16.4, 0x3A79BB, 0xA6C0CF, 0xFBDFAE, 0xFFE6B2, 0xBDC0D0, 0xEBD6BC, 0),
    (17.7, 0x3E5C9A, 0xD9A286, 0xFFCB7C, 0xFFC783, 0xA69BB4, 0xEBB494, .04),
    (18.5, 0x25336F, 0x96578A, 0xF58A63, 0xF0906E, 0x6F6194, 0xB0718C, .35),
    (19.4, 0x0F1B45, 0x343D7C, 0x7B639A, 0x9A93CC, 0x4A5182, 0x565588, .85),
    (21, 0x070E25, 0x0F1F44, 0x203762, 0x8598C9, 0x36486F, 0x213459, 1),
    (24, 0x060C20, 0x0D1C3E, 0x1D3359, 0x8296C6, 0x34466F, 0x1E3054, 1),
  ];
}

/// What the land is made of, before any light falls on it.
abstract final class Matter {
  static const snow = Color(0xFFF9FCFF);
  static const ice = Color(0xFFCDEBF6);
  static const sand = Color(0xFFF0DCB0);
  static const trail = Color(0xFFE2C9A0);
  static const conifer = Color(0xFF2F6350);
  static const broadleaf = Color(0xFF3E7A4B);
  static const bamboo = Color(0xFF8BA552);
  static const meadow = Color(0xFF86AC52);
  static const dryGrass = Color(0xFFC7AE66);
  static const lake = Color(0xFF2FA7AE);
  static const river = Color(0xFF5FB4C4);
  static const sea = Color(0xFF2C86A8);
  static const wood = Color(0xFF7A5238);
  static const lime = Color(0xFFF6F0E4);
  static const maroon = Color(0xFF8E2F33);
  static const buransh = Color(0xFFDB2F4E);

  static Color rock(Rock r) => switch (r) {
    Rock.granite => const Color(0xFF8C97A8),
    Rock.basalt => const Color(0xFF66696F),
    Rock.ochre => const Color(0xFFC99468),
    Rock.slate => const Color(0xFF6F7C90),
    Rock.laterite => const Color(0xFFB0694A),
  };

  static Color ground(Ground g) => switch (g) {
    Ground.snow => snow,
    Ground.meadow => meadow,
    Ground.forestFloor => const Color(0xFF6C7B48),
    Ground.scree => const Color(0xFFA79B8C),
    Ground.sand => sand,
    Ground.ice => ice,
  };
}
