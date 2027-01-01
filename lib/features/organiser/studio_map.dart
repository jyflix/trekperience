import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/map/india_map.dart';
import '../../core/map/india_shapes.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import 'studio_draft.dart';

/// Names as the treks in the app write them, for the codes on the map.
List<String> statesAt(String code) => code == 'jk'
    ? const ['Jammu and Kashmir', 'Ladakh']
    : [IndiaGeometry.names[code]!.replaceAll('&', 'and')];

/// Which of the two places on the map is being marked.
enum MapMark { base, high }

/// India, to put a trek on. The first tap picks the state and flies there, the
/// next ones put the stone down, each from closer by.
class StudioMap extends StatefulWidget {
  const StudioMap({
    required this.draft,
    required this.mark,
    required this.onStates,
    required this.onPlace,
    super.key,
  });

  final StudioDraft draft;
  final MapMark mark;

  /// The shape that was tapped may stand for two.
  final ValueChanged<List<String>> onStates;
  final ValueChanged<LatLng> onPlace;

  @override
  State<StudioMap> createState() => _StudioMapState();
}

class _StudioMapState extends State<StudioMap> {
  static const _pad = EdgeInsets.all(14);
  static const _closest = 9.0;

  /// Where the map looks. Null is all of India.
  late MapFocus? _focus = switch ((_marked, _code)) {
    (final at?, _) => (lat: at.lat, lng: at.lng, zoom: _closest),
    (_, final code?) => _on(code),
    _ => null,
  };

  LatLng? get _marked => widget.mark == MapMark.base
      ? widget.draft.baseAt
      : widget.draft.highAt ?? widget.draft.baseAt;

  String? get _code => widget.draft.state.isEmpty ? null : IndiaGeometry.codeOf(widget.draft.state);

  @override
  void didUpdateWidget(StudioMap old) {
    super.didUpdateWidget(old);
    final at = _marked;
    if (old.draft.state != widget.draft.state && _code != null && at == null) {
      _focus = _on(_code!);
    } else if (at != null &&
        (old.mark != widget.mark || old.draft.baseAt != widget.draft.baseAt && _focus == null)) {
      _focus = (lat: at.lat, lng: at.lng, zoom: _closest);
    }
  }

  /// A state, as large as fits.
  MapFocus _on(String code) {
    final box = IndiaGeometry.bounds[code]!;
    final zoom = math.min(
      indiaFrameWidth / (box.width * 1.25),
      indiaFrameHeight / (box.height * 1.25),
    );
    final middle = _unproject(box.center);
    return (lat: middle.lat, lng: middle.lng, zoom: zoom.clamp(1.0, _closest));
  }

  /// Map units back to the globe: [IndiaGeometry.project] the other way round.
  static LatLng _unproject(Offset at) {
    final origin = IndiaGeometry.project(0, 0);
    final perLng = IndiaGeometry.project(0, 1).dx - origin.dx;
    // One unit of latitude in Mercator, read off at a place well away from 0.
    double merc(double lat) => math.log(math.tan(math.pi / 4 + lat * math.pi / 360));
    final perMerc = (IndiaGeometry.project(30, 0).dy - origin.dy) / merc(30);
    final y = (at.dy - origin.dy) / perMerc;
    return (
      lat: (math.atan(math.exp(y)) - math.pi / 4) * 360 / math.pi,
      lng: (at.dx - origin.dx) / perLng,
    );
  }

  void _tap(Offset at, Size size) {
    final focus = _focus;
    final fit = math.min(
      (size.width - _pad.horizontal) / indiaFrameWidth,
      (size.height - _pad.vertical) / indiaFrameHeight,
    );
    final centre = focus == null
        ? const Offset(indiaFrameWidth / 2, indiaFrameHeight / 2)
        : IndiaGeometry.project(focus.lat, focus.lng);
    final on = centre + (at - size.center(Offset.zero)) / (fit * (focus?.zoom ?? 1));
    final code = IndiaGeometry.states.entries
        .where((state) => state.value.contains(on))
        .firstOrNull
        ?.key;
    if (code == null) return;
    Haptics.tap();
    if (focus == null || code != _code) {
      widget.onStates(statesAt(code));
      setState(() => _focus = _on(code));
      return;
    }
    final place = _unproject(on);
    // Four decimals are eleven metres, and more than a finger can tell.
    double round(double v) => (v * 1e4).roundToDouble() / 1e4;
    widget.onPlace((lat: round(place.lat), lng: round(place.lng)));
    setState(() => _focus = (lat: place.lat, lng: place.lng, zoom: _closest));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final draft = widget.draft;
    final code = _code;
    final at = _marked;
    final what = widget.mark == MapMark.base ? 'the trailhead' : 'the highest point';
    final words = draft.state.isEmpty
        ? 'Tap the state it is in.'
        : at == null
        ? 'Now tap $what.'
        : 'Tap again to move $what.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: Corners.cardAll,
          child: ColoredBox(
            color: c.sunken,
            child: SizedBox(
              height: 320,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LayoutBuilder(
                    builder: (context, box) => Semantics(
                      label: 'Map of India. $words You can also type the coordinates below.',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTapUp: (d) => _tap(d.localPosition, box.biggest),
                        child: AbsorbPointer(
                          child: ExcludeSemantics(
                            child: IndiaMap(
                              interactive: false,
                              padding: _pad,
                              focus: _focus,
                              lit: {?code},
                              selected: widget.mark.name,
                              pins: [
                                if (draft.baseAt case final base?)
                                  MapPin(
                                    id: MapMark.base.name,
                                    lat: base.lat,
                                    lng: base.lng,
                                    color: c.sun,
                                    label: draft.baseName.isEmpty ? 'Trailhead' : draft.baseName,
                                  ),
                                if (draft.highAt case final high?)
                                  MapPin(
                                    id: MapMark.high.name,
                                    lat: high.lat,
                                    lng: high.lng,
                                    color: c.danger,
                                    label: draft.highest?.name ?? 'Highest point',
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_focus != null)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: RoundAction(
                        icon: Icons.zoom_out_map_rounded,
                        label: 'All of India',
                        onPressed: () => setState(() => _focus = null),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(words, style: Type.small.soft(context)),
      ],
    );
  }
}

/// "30.9931, 78.5213" as a place in India, or null.
LatLng? placeIn(String typed) {
  final numbers = [
    for (final match in RegExp(r'\d+(\.\d+)?').allMatches(typed)) double.parse(match[0]!),
  ];
  if (numbers.length != 2) return null;
  final (lat, lng) = (numbers[0], numbers[1]);
  return lat >= 6 && lat <= 37.5 && lng >= 68 && lng <= 97.5 ? (lat: lat, lng: lng) : null;
}

String placeInWords(LatLng at) => '${at.lat.toStringAsFixed(4)}, ${at.lng.toStringAsFixed(4)}';
