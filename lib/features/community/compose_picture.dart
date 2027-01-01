import 'package:material_ui/material_ui.dart';

import '../../common/weather_glyph.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/weather/weather.dart';
import 'draft.dart';
import 'plan_ticket.dart' show SideBySide;
import 'post_picture.dart';
import 'sky_strip.dart';

/// The picture of a story while it is being made. The sun can be dragged right
/// across the sky, and the weather changes with a tap.
class PictureDesk extends StatelessWidget {
  const PictureDesk({
    required this.draft,
    required this.hour,
    required this.onHour,
    required this.onAir,
    required this.onPickTrek,
    required this.onChange,
    required this.onPhoto,
    super.key,
  });

  final Draft draft;
  final ValueNotifier<double> hour;
  final ValueChanged<double> onHour;
  final ValueChanged<Air> onAir;
  final VoidCallback onPickTrek;

  /// Asks for another kind of picture.
  final VoidCallback onChange;
  final VoidCallback onPhoto;

  static const _height = 212.0;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
    curve: Motion.ascend,
    alignment: Alignment.topCenter,
    child: !draft.hasScene && !draft.hasPhoto
        ? _Blank(draft, onPickTrek: onPickTrek, onPhoto: onPhoto)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    draft.hasScene ? _sky(context) : _photo(),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: RoundAction(
                        icon: Icons.photo_library_outlined,
                        label: 'Change the picture',
                        onScene: true,
                        onPressed: onChange,
                      ),
                    ),
                  ],
                ),
              ),
              if (draft.hasScene)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SkyStrip(hour: hour, air: draft.air, onChanged: onHour),
                      WeatherPicks(picked: draft.air, onPick: onAir),
                    ],
                  ),
                ),
            ],
          ),
  );

  Widget _photo() => PostPicture(scene: null, photo: draft.photo, trekId: draft.trek?.id);

  Widget _sky(BuildContext context) => LayoutBuilder(
    builder: (context, box) => GestureDetector(
      // The sun needs 15.5 hours from edge to edge, so at this speed it stays
      // under the finger.
      onHorizontalDragUpdate: (touch) =>
          onHour(SkyStrip.clampHour(hour.value + touch.delta.dx / box.maxWidth * 15.5)),
      excludeFromSemantics: true,
      child: ValueListenableBuilder(
        valueListenable: hour,
        builder: (_, now, _) => PostPicture(
          scene: draft.trek!.scene.copyWith(air: draft.air),
          photo: null,
          trekId: draft.trek!.id,
          hour: now,
          alive: true,
        ),
      ),
    ),
  );
}

/// Before there is anything to paint.
class _Blank extends StatelessWidget {
  const _Blank(this.draft, {required this.onPickTrek, required this.onPhoto});

  final Draft draft;
  final VoidCallback onPickTrek;
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
    child: DecoratedBox(
      decoration: BoxDecoration(color: context.palette.sunken, borderRadius: Corners.controlAll),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              draft.picture == Picture.none
                  ? 'This story goes out without a picture.'
                  : 'Choose the trek and paint its view, or add a photo of your own.',
              style: Type.small.ink(context),
            ),
            const SizedBox(height: 13),
            SideBySide(
              children: [
                _Choice(Icons.landscape_rounded, 'Paint a view', onPickTrek),
                _Choice(Icons.photo_camera_outlined, 'Add a photo', onPhoto),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      focusRadius: Corners.controlAll,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: c.surface, borderRadius: Corners.controlAll),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: c.ink),
            const SizedBox(width: 9),
            Flexible(child: Text(label, style: Type.label.ink(context))),
          ],
        ),
      ),
    );
  }
}

/// The weather, as five small skies.
class WeatherPicks extends StatelessWidget {
  const WeatherPicks({required this.picked, required this.onPick, super.key});

  final Air picked;
  final ValueChanged<Air> onPick;

  static const _kinds = {
    Air.clear: (WeatherKind.clear, 'Clear'),
    Air.cloud: (WeatherKind.cloudy, 'Cloud'),
    Air.mist: (WeatherKind.fog, 'Mist'),
    Air.snow: (WeatherKind.snow, 'Snow'),
    Air.rain: (WeatherKind.rain, 'Rain'),
  };

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: Row(
      children: [
        for (final MapEntry(key: air, value: (kind, name)) in _kinds.entries)
          Expanded(
            child: Pressable(
              onTap: () => onPick(air),
              label: name,
              selected: air == picked,
              focusRadius: Corners.controlAll,
              child: AnimatedContainer(
                duration: Motion.quick,
                padding: const EdgeInsets.only(top: 5, bottom: 8),
                decoration: BoxDecoration(
                  color: air == picked
                      ? context.palette.sunken
                      : context.palette.sunken.withValues(alpha: 0),
                  borderRadius: Corners.controlAll,
                ),
                child: Column(
                  children: [
                    WeatherGlyph(kind, size: 32, alive: air == picked),
                    Text(
                      name,
                      maxLines: 1,
                      style: Type.caption.copyWith(
                        color: air == picked ? context.palette.ink : context.palette.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The other pictures a story can have. Returns null when nothing was picked.
Future<PictureChoice?> askForPicture(BuildContext context, Draft draft) =>
    showTrailSheet<PictureChoice>(
      context,
      title: 'The picture',
      builder: (sheet) {
        void pick(PictureChoice choice) => Navigator.of(sheet).pop(choice);
        return Column(
          children: [
            if (draft.picture != Picture.painted)
              TrailRow(
                icon: Icons.landscape_rounded,
                title: 'Paint the view',
                detail: 'The trek at any hour, in any weather',
                onTap: () => pick(PictureChoice.paint),
              ),
            TrailRow(
              icon: Icons.photo_library_outlined,
              title: 'Choose a photo',
              detail: 'From this phone',
              onTap: () => pick(PictureChoice.gallery),
            ),
            TrailRow(
              icon: Icons.photo_camera_outlined,
              title: 'Take a photo now',
              onTap: () => pick(PictureChoice.camera),
            ),
            if (draft.picture != Picture.none)
              TrailRow(
                icon: Icons.subject_rounded,
                title: 'Words only',
                onTap: () => pick(PictureChoice.none),
              ),
          ],
        );
      },
    );

enum PictureChoice { paint, gallery, camera, none }

/// Shown when the phone keeps its camera or photos to itself.
Future<void> explainRefusal(
  BuildContext context, {
  required bool camera,
  required VoidCallback onSettings,
  required VoidCallback onPaint,
}) => showTrailSheet<void>(
  context,
  title: camera ? 'The camera is switched off for this app' : 'Your photos are closed to this app',
  builder: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'You can allow ${camera ? 'the camera' : 'photos'} in the phone settings. Or paint the '
        'view instead: it needs no permission.',
        style: Type.body.soft(context),
      ),
      const SizedBox(height: 20),
      SunButton(
        label: 'Paint the view',
        onPressed: () {
          Navigator.of(sheet).pop();
          onPaint();
        },
      ),
      const SizedBox(height: 10),
      QuietButton(
        label: 'Open phone settings',
        expand: true,
        onPressed: () {
          Navigator.of(sheet).pop();
          onSettings();
        },
      ),
    ],
  ),
);
