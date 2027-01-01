import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'turn.dart';

/// The stars and the Milky Way, unpacked into numbers a phone can turn quickly.
class StarMap {
  StarMap._(this.ways, this.magnitudes, this.colours, this._places, this.haze, this.hazeLight);

  /// Reads what `tool/build_sky.py` wrote.
  factory StarMap.unpack({
    required String stars,
    required Map<int, int> places,
    required String milkyWay,
    required int along,
    required int across,
    required double reach,
  }) {
    final bytes = ByteData.sublistView(base64.decode(stars));
    final count = bytes.lengthInBytes ~/ 6;
    final ways = Float32List(count * 3);
    final magnitudes = Float32List(count);
    final colours = Float32List(count);
    for (var i = 0; i < count; i++) {
      final at = i * 6;
      final way = wayOf(
        bytes.getUint16(at, Endian.little) / 65536 * 2 * math.pi,
        bytes.getInt16(at + 2, Endian.little) / 32767 * math.pi / 2,
      );
      ways[i * 3] = way.x;
      ways[i * 3 + 1] = way.y;
      ways[i * 3 + 2] = way.z;
      magnitudes[i] = bytes.getUint8(at + 4) / 32 - 2;
      colours[i] = bytes.getUint8(at + 5) / 80 - .5;
    }

    final light = base64.decode(milkyWay);
    final haze = Float32List(along * across * 3);
    for (var i = 0; i < along; i++) {
      for (var j = 0; j < across; j++) {
        final way = _galaxy.back(
          wayOf(i / along * 2 * math.pi, radians(-reach + 2 * reach * j / (across - 1))),
        );
        final k = (i * across + j) * 3;
        haze[k] = way.x;
        haze[k + 1] = way.y;
        haze[k + 2] = way.z;
      }
    }
    return StarMap._(ways, magnitudes, colours, places, haze, light)
      ..hazeMesh = _mesh(along, across);
  }

  /// Three numbers a star, brightest star first.
  final Float32List ways;
  final Float32List magnitudes;

  /// B-V: about 0 for a blue-white star, 1.5 for an orange one.
  final Float32List colours;
  final Map<int, int> _places;

  /// The corners of the Milky Way's mesh, three numbers each.
  final Float32List haze;
  final Uint8List hazeLight;

  /// Triangles between those corners.
  late final Uint16List hazeMesh;

  int get count => magnitudes.length;

  /// Where a star stands in the lists, by its Hipparcos number.
  int placeOf(int star) => _places[star]!;

  Way way(int star) {
    final i = placeOf(star) * 3;
    return (x: ways[i], y: ways[i + 1], z: ways[i + 2]);
  }

  double magnitude(int star) => magnitudes[placeOf(star)];

  static Uint16List _mesh(int along, int across) {
    final mesh = Uint16List(along * (across - 1) * 6);
    var k = 0;
    for (var i = 0; i < along; i++) {
      final next = (i + 1) % along;
      for (var j = 0; j < across - 1; j++) {
        final a = i * across + j, b = next * across + j;
        for (final corner in [a, b, a + 1, a + 1, b, b + 1]) {
          mesh[k++] = corner;
        }
      }
    }
    return mesh;
  }

  /// From the star list's axes to the galaxy's own.
  static const _galaxy = Turn(
    (x: -.0548755604, y: -.8734370902, z: -.4838350155),
    (x: .4941094279, y: -.4448296300, z: .7469822445),
    (x: -.8676661490, y: -.1980763734, z: .4559837762),
  );

  /// A point in the middle of the Milky Way, by galactic longitude in degrees.
  static Way galactic(double longitude) => _galaxy.back(wayOf(radians(longitude), 0));
}
