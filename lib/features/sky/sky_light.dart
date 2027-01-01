import 'dart:math' as math;
import 'dart:ui';

import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart';
import '../../domain/sky/sky_moment.dart';
import '../../domain/sky/turn.dart';

/// The colours of the sky by the height of the Sun, taken from the scenery so
/// that the night here is the night of the dioramas.
class SkyLight {
  factory SkyLight.of(SkyMoment sky) {
    final sun = degrees(sky.sun.altitude);
    final morning = sky.sun.azimuth < math.pi;
    final light = Light.at(_hour(sun, morning: morning));
    // Out here nothing lights the air from below: darker than over a town.
    final deep = smoothstep(-9, -18, sun);
    final moon = sky.moonDrowns;
    Color tone(Color c, double keep) {
      final dark = Color.lerp(const Color(0xFF03060F), c, lerp(1, keep, deep))!;
      return Color.lerp(dark, const Color(0xFF2E4270), moon * .42 * deep)!;
    }

    return SkyLight._(
      top: tone(light.skyTop, .78),
      middle: tone(light.skyMid, .74),
      low: tone(light.skyLow, .8),
      away: tone(Color.lerp(light.skyMid, light.skyTop, .35)!, .8),
      glow: smoothstep(-17, -4, sun),
      deep: deep,
      sunAzimuth: sky.sun.azimuth,
    );
  }

  const SkyLight._({
    required this.top,
    required this.middle,
    required this.low,
    required this.away,
    required this.glow,
    required this.deep,
    required this.sunAzimuth,
  });

  final Color top;
  final Color middle;
  final Color low;

  /// Over the horizon on the side where the Sun is not.
  final Color away;

  /// How much of the evening or morning is still on the horizon.
  final double glow;

  /// 0 in twilight, 1 when it is as dark as it gets.
  final double deep;
  final double sunAzimuth;

  /// The colour of the sky at a bearing and a height, in radians.
  Color at(double azimuth, double altitude) {
    final apart = turnBetween(azimuth, sunAzimuth) / 1.15;
    final warm = glow * math.exp(-apart * apart) + (1 - glow);
    final foot = Color.lerp(away, low, warm)!;
    final h = degrees(altitude);
    if (h < 32) return Color.lerp(foot, middle, smoothstep(-4, 34, h))!;
    return Color.lerp(middle, top, smoothstep(28, 88, h))!;
  }

  /// The hour at which the scenery paints the sky for a Sun of this height.
  static double _hour(double sun, {required bool morning}) {
    const evening = [
      (4.0, 17.7),
      (0.0, 18.3),
      (-4.0, 18.6),
      (-12.0, 19.6),
      (-18.0, 21.0),
      (-30.0, 24.0),
    ];
    const dawn = [(4.0, 6.5), (0.0, 5.9), (-6.0, 5.3), (-12.0, 4.8), (-18.0, 4.0), (-30.0, 0.0)];
    final keys = morning ? dawn : evening;
    for (var i = 1; i < keys.length; i++) {
      final (a, from) = keys[i - 1];
      final (b, to) = keys[i];
      if (sun >= b) return lerp(from, to, clamp01((a - sun) / (a - b)));
    }
    return keys.last.$2;
  }
}
