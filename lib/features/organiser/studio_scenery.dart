import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/studio_draft.dart';
import 'studio_parts.dart';

/// Takes the world into the organiser's own hands.
class SceneStep extends StatelessWidget {
  const SceneStep({required this.draft, required this.change, super.key});

  final StudioDraft draft;
  final Change change;

  static const _lands = {
    Landform.alpine: 'Peaks',
    Landform.rolling: 'Hills',
    Landform.mesa: 'Plateau',
    Landform.canyon: 'Cold desert',
    Landform.coast: 'Coast',
    Landform.jungle: 'Jungle',
  };
  static const _grounds = {
    Ground.meadow: 'Meadow',
    Ground.forestFloor: 'Forest floor',
    Ground.scree: 'Loose stones',
    Ground.sand: 'Sand',
    Ground.snow: 'Snow',
    Ground.ice: 'Ice',
  };
  static const _floras = {
    Flora.none: 'Nothing',
    Flora.conifer: 'Deodar and pine',
    Flora.rhododendron: 'Buransh',
    Flora.broadleaf: 'Broad leaves',
    Flora.bamboo: 'Bamboo',
    Flora.palm: 'Palms',
    Flora.blossom: 'Flowers',
  };
  static const _airs = {
    Air.clear: 'Clear',
    Air.cloud: 'Clouds',
    Air.mist: 'Mist',
    Air.snow: 'Snowfall',
    Air.rain: 'Rain',
  };
  static const _rocks = {
    Rock.granite: 'Granite',
    Rock.basalt: 'Basalt',
    Rock.ochre: 'Ochre',
    Rock.slate: 'Slate',
    Rock.laterite: 'Laterite',
  };
  static const _marks = {
    Landmark.lake: 'Lake',
    Landmark.river: 'River',
    Landmark.sea: 'Sea',
    Landmark.waterfall: 'Waterfall',
    Landmark.tents: 'Tents',
    Landmark.prayerFlags: 'Prayer flags',
    Landmark.fort: 'Fort',
    Landmark.monastery: 'Monastery',
    Landmark.temple: 'Temple',
    Landmark.rootBridge: 'Root bridge',
    Landmark.steps: 'Stone steps',
  };

  void _set(SceneSpec next) => change((d) => d.copyWith(ownScene: () => next));

  @override
  Widget build(BuildContext context) {
    final scene = draft.scene;
    Widget choose<T>(Map<T, String> names, T picked, SceneSpec Function(T option) next) => Chips<T>(
      options: names.keys,
      label: (option) => names[option]!,
      isPicked: (option) => option == picked,
      onTap: (option) {
        Haptics.tick();
        _set(next(option));
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          draft.ownScene == null
              ? 'This is what your own facts look like: the region, the heights, the months. '
                    'Change anything that is not right.'
              : 'You have taken over from here. What you write on the other pages no longer '
                    'changes it.',
          style: Type.body.soft(context),
        ),
        if (draft.ownScene != null) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(
              label: 'Follow the facts again',
              icon: Icons.undo_rounded,
              onPressed: () => change((d) => d.copyWith(ownScene: () => null)),
            ),
          ),
        ],
        Ask(
          'The land',
          child: _Lands(
            scene: scene,
            names: _lands,
            onPick: (land) => _set(
              scene.copyWith(
                land: land,
                // No coast without its sea.
                landmarks: land == Landform.coast
                    ? {...scene.landmarks, Landmark.sea}
                    : scene.landmarks.difference({Landmark.sea}),
              ),
            ),
          ),
        ),
        Ask(
          'Under your boots',
          child: choose(_grounds, scene.ground, (v) => scene.copyWith(ground: v)),
        ),
        Ask('What grows', child: choose(_floras, scene.flora, (v) => scene.copyWith(flora: v))),
        Ask('In the air', child: choose(_airs, scene.air, (v) => scene.copyWith(air: v))),
        Ask(
          'What you come past',
          child: Chips<Landmark>(
            options: _marks.keys,
            label: (mark) => _marks[mark]!,
            isPicked: scene.landmarks.contains,
            onTap: (mark) {
              Haptics.tick();
              _set(
                scene.copyWith(
                  landmarks: scene.landmarks.contains(mark)
                      ? scene.landmarks.difference({mark})
                      : {...scene.landmarks, mark},
                ),
              );
            },
          ),
        ),
        Ask('The rock', child: choose(_rocks, scene.rock, (v) => scene.copyWith(rock: v))),
        const SizedBox(height: 20),
        _Dial(
          label: 'Hour of the day',
          value: scene.hour,
          min: 4,
          max: 22,
          steps: 36,
          words: (v) => Format.time(DateTime(2000, 1, 1, v.floor(), (v % 1 * 60).round())),
          onChanged: (v) => _set(scene.copyWith(hour: v)),
        ),
        _Dial(
          label: 'How tall the ridges stand',
          value: scene.relief,
          min: .2,
          max: 1,
          steps: 8,
          words: (v) => switch (v) {
            < .45 => 'Low',
            < .75 => 'Middling',
            _ => 'Towering',
          },
          onChanged: (v) => _set(scene.copyWith(relief: (v * 10).round() / 10)),
        ),
        _Dial(
          label: 'Snow on them',
          value: scene.snowline,
          min: 0,
          max: 1,
          steps: 10,
          words: (v) => switch (v) {
            0 => 'None',
            < .45 => 'On the tops',
            < .8 => 'Half way down',
            _ => 'Everywhere',
          },
          onChanged: (v) => _set(scene.copyWith(snowline: (v * 10).round() / 10)),
        ),
      ],
    );
  }
}

/// The same scene on every kind of land, as small stones.
class _Lands extends StatelessWidget {
  const _Lands({required this.scene, required this.names, required this.onPick});

  final SceneSpec scene;
  final Map<Landform, String> names;
  final ValueChanged<Landform> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = (box.maxWidth - 24) / 3;
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: Wrap(
            spacing: 12,
            runSpacing: 14,
            children: [
              for (final MapEntry(key: land, value: name) in names.entries)
                SizedBox(
                  width: wide,
                  child: Pressable(
                    onTap: () => onPick(land),
                    selected: land == scene.land,
                    label: name,
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: Motion.base,
                          height: wide * .92,
                          decoration: ShapeDecoration(
                            shape: StoneBorder(
                              foot: 12,
                              rise: wide * .42,
                              side: BorderSide(
                                color: land == scene.land ? c.ink : c.line,
                                width: land == scene.land ? 3 : 1,
                              ),
                            ),
                          ),
                          padding: EdgeInsets.all(land == scene.land ? 5 : 1),
                          child: ClipPath(
                            clipper: ShapeBorderClipper(
                              shape: StoneBorder(foot: 9, rise: wide * .39),
                            ),
                            // Each keeps its own look, so that only a choice
                            // of land changes this row.
                            child: RepaintBoundary(
                              child: Diorama(scene: _sample(land), alive: false),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: (land == scene.land ? Type.smallStrong : Type.small).ink(context),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static SceneSpec _sample(Landform land) => SceneSpec(
    seed: 12 + land.index,
    land: land,
    ground: switch (land) {
      Landform.coast => Ground.sand,
      Landform.canyon => Ground.scree,
      Landform.jungle => Ground.forestFloor,
      _ => Ground.meadow,
    },
    flora: switch (land) {
      Landform.coast => Flora.palm,
      Landform.canyon => Flora.none,
      Landform.alpine => Flora.conifer,
      _ => Flora.broadleaf,
    },
    rock: switch (land) {
      Landform.canyon => Rock.ochre,
      Landform.mesa => Rock.basalt,
      _ => Rock.granite,
    },
    landmarks: {if (land == Landform.coast) Landmark.sea},
    hour: 9,
    relief: .8,
    snowline: land == Landform.alpine ? .6 : 0,
  );
}

/// A slider that says what it is set to in words.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.steps,
    required this.words,
    required this.onChanged,
  });

  final String label;
  final double value, min, max;
  final int steps;
  final String Function(double value) words;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(label, style: Type.smallStrong.ink(context)),
            Text(words(value), style: Type.small.soft(context)),
          ],
        ),
        MergeSemantics(
          child: Semantics(
            label: label,
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: steps,
              semanticFormatterCallback: words,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    ),
  );
}
