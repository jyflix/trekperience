import 'dart:math' as math;

/// Smooth, repeatable randomness for shaping land.
class Noise {
  Noise(int seed) : _random = math.Random(seed) {
    _table = List.generate(512, (_) => _random.nextDouble());
  }

  final math.Random _random;
  late final List<double> _table;

  /// The next value of the underlying generator, 0-1.
  double next() => _random.nextDouble();

  double range(double a, double b) => a + (b - a) * _random.nextDouble();

  /// Value noise, 0-1.
  double at(double x) {
    final i = x.floor();
    final f = x - i;
    final u = f * f * (3 - 2 * f);
    final a = _table[i & 511];
    final b = _table[(i + 1) & 511];
    return a + (b - a) * u;
  }

  /// Several octaves of [at], 0-1.
  double layered(double x, {int octaves = 4, double gain = .5}) {
    var sum = 0.0, amp = 1.0, norm = 0.0, freq = 1.0;
    for (var o = 0; o < octaves; o++) {
      sum += at(x * freq + o * 37.7) * amp;
      norm += amp;
      amp *= gain;
      freq *= 2.03;
    }
    return sum / norm;
  }
}

double lerp(double a, double b, double t) => a + (b - a) * t;

double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

double smoothstep(double a, double b, double x) {
  final t = clamp01((x - a) / (b - a));
  return t * t * (3 - 2 * t);
}
