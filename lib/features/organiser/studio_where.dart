import 'package:material_ui/material_ui.dart';

import '../../core/map/india_shapes.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/studio_draft.dart';
import '../../domain/domain.dart';
import 'studio_check.dart';
import 'studio_map.dart';
import 'studio_parts.dart';

/// The name, the place on the map and how to get there.
class WhereStep extends StatefulWidget {
  const WhereStep({required this.draft, required this.change, super.key});

  final StudioDraft draft;
  final Change change;

  @override
  State<WhereStep> createState() => _WhereStepState();
}

class _WhereStepState extends State<WhereStep> {
  MapMark _mark = MapMark.base;

  void _inState(String state) {
    if (state == widget.draft.state) return;
    final regions = regionsFor(state);
    widget.change(
      (d) => d.copyWith(
        state: state,
        // Only when there is nothing to choose.
        region: () => regions.contains(d.region)
            ? d.region
            : regions.length == 1
            ? regions.single
            : null,
      ),
    );
  }

  Future<void> _fromList() async {
    final states = [for (final shape in indiaStates) ...statesAt(shape.code)]..sort();
    final state = await showTrailSheet<String>(
      context,
      title: 'Which state?',
      tall: true,
      builder: (sheet) => Column(
        children: [
          for (final state in states)
            TrailRow(title: state, onTap: () => Navigator.of(sheet).pop(state)),
        ],
      ),
    );
    if (state != null) _inState(state);
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft, change = widget.change;
    final shared = statesAt('jk');
    final regions = draft.state.isEmpty ? const <TrekRegion>[] : regionsFor(draft.state);
    final at = _mark == MapMark.base ? draft.baseAt : draft.highAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Entry(
          label: 'Name of the trek',
          initial: draft.name,
          onChanged: (v) => change((d) => d.copyWith(name: v)),
        ),
        const SizedBox(height: 16),
        Entry(
          label: 'The name in Devanagari',
          help: 'It stands under the other one. Leave it out if you are not sure.',
          initial: draft.devanagari,
          onChanged: (v) => change((d) => d.copyWith(devanagari: v)),
        ),
        Ask(
          'On the map',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (draft.baseAt != null) ...[
                Segments<MapMark>(
                  options: const {MapMark.base: 'Trailhead', MapMark.high: 'Highest point'},
                  value: _mark,
                  onChanged: (mark) => setState(() => _mark = mark),
                ),
                const SizedBox(height: 12),
              ],
              StudioMap(
                draft: draft,
                mark: _mark,
                onStates: (states) =>
                    _inState(states.contains(draft.state) ? draft.state : states.first),
                onPlace: (place) => change(
                  (d) => _mark == MapMark.base
                      ? d.copyWith(baseAt: () => place)
                      : d.copyWith(highAt: () => place),
                ),
              ),
              if (_mark == MapMark.high && draft.highAt == null)
                Text(
                  'You can leave this one out. The weather is then taken for the trailhead.',
                  style: Type.small.soft(context),
                ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: QuietButton(
                  label: draft.state.isEmpty ? 'Pick the state from a list' : draft.state,
                  icon: Icons.list_rounded,
                  onPressed: _fromList,
                ),
              ),
              if (draft.state.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Coordinates(
                  key: ValueKey(_mark),
                  label: _mark == MapMark.base
                      ? 'Coordinates of the trailhead'
                      : 'Coordinates of the highest point',
                  at: at,
                  onChanged: (place) => change(
                    (d) => _mark == MapMark.base
                        ? d.copyWith(baseAt: () => place)
                        : d.copyWith(highAt: () => place),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (shared.contains(draft.state))
          Ask(
            'Which of the two?',
            why: 'They share one shape on this map.',
            child: Chips<String>(
              options: shared,
              label: (state) => state,
              isPicked: (state) => state == draft.state,
              onTap: _inState,
            ),
          ),
        if (regions.length > 1)
          Ask(
            'Which mountains?',
            why: regions.length == TrekRegion.values.length
                ? 'The app has none for ${draft.state} yet. Pick the closest.'
                : null,
            child: Chips<TrekRegion>(
              options: regions,
              label: (region) => region.label,
              isPicked: (region) => region == draft.region,
              onTap: (region) => change((d) => d.copyWith(region: () => region)),
            ),
          ),
        Ask(
          'The trailhead',
          why: 'Where the road ends and the walk begins.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Pair(
                Entry(
                  label: 'Village or place',
                  initial: draft.baseName,
                  onChanged: (v) => change((d) => d.copyWith(baseName: v)),
                ),
                NumberEntry(
                  label: 'Height',
                  unit: 'm',
                  initial: draft.baseAltitudeM,
                  onChanged: (v) => change((d) => d.copyWith(baseAltitudeM: () => v?.round())),
                ),
              ),
              const SizedBox(height: 16),
              Entry(
                label: 'District',
                initial: draft.district,
                onChanged: (v) => change((d) => d.copyWith(district: v)),
              ),
              const SizedBox(height: 16),
              Entry(
                label: 'Getting there',
                help: 'The nearest station and airport, and how to go on from there.',
                initial: draft.gettingThere,
                lines: 2,
                onChanged: (v) => change((d) => d.copyWith(gettingThere: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// For a place that is known better than a finger can point. Follows the map
/// while nobody is typing.
class _Coordinates extends StatefulWidget {
  const _Coordinates({required this.label, required this.at, required this.onChanged, super.key});

  final String label;
  final LatLng? at;
  final ValueChanged<LatLng?> onChanged;

  @override
  State<_Coordinates> createState() => _CoordinatesState();
}

class _CoordinatesState extends State<_Coordinates> {
  late final _text = TextEditingController(text: _words);
  final _focus = FocusNode();

  String get _words => widget.at == null ? '' : placeInWords(widget.at!);

  @override
  void didUpdateWidget(_Coordinates old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at && placeIn(_text.text) != widget.at) _text.text = _words;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _text,
    builder: (context, _) => Entry(
      label: widget.label,
      controller: _text,
      focusNode: _focus,
      hint: '30.9931, 78.5213',
      help: 'Latitude, then longitude, as your maps app shows them.',
      error: _text.text.trim().length > 12 && placeIn(_text.text) == null
          ? 'That is not a place in India. Latitude comes first.'
          : null,
      keyboard: TextInputType.datetime,
      onChanged: (typed) {
        if (placeIn(typed) case final place?) widget.onChanged(place);
      },
    ),
  );
}
