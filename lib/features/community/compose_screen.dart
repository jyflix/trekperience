import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/trek_picker.dart';
import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show lerp;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/pick_day.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/photo_errand.dart';
import '../../data/store/posts.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import 'city_sheet.dart';
import 'compose_card.dart';
import 'compose_picture.dart';
import 'draft.dart';
import 'just_shared.dart';
import 'photos.dart';
import 'send_off.dart';
import 'sky_strip.dart';
import 'voice.dart';
import 'voice_note.dart';

/// Where a story, a question or a plan is written. What you write on is the
/// post itself, and once it is shared it goes off to the fire as a spark.
class ComposeScreen extends ConsumerStatefulWidget {
  const ComposeScreen({super.key});

  @override
  ConsumerState<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends ConsumerState<ComposeScreen> with TickerProviderStateMixin {
  final _words = TextEditingController();
  final _typing = FocusNode();
  final _card = GlobalKey();
  final _ticks = HourTicks();

  /// The hour the picture is lit at.
  final _hour = ValueNotifier<double>(7);

  /// Brings the sun up over a trek that has just been chosen.
  late final AnimationController _sunrise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..addListener(() => _hour.value = lerp(_from, _to, Motion.cross.transform(_sunrise.value)));
  double _from = 0, _to = 0;

  late final _sending =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 940))
        ..addStatusListener((status) {
          if (status.isCompleted) _arrive();
        });

  Draft? _begun;
  Draft get _draft => _begun!;
  bool _done = false;

  /// Whether the day of the plan is one they chose.
  bool _isDayChosen = false;

  /// Whether the photo belongs to a post now.
  bool _shared = false;
  late final PhotoSource _photos = ref.read(photoSourceProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _begun ??= _resume() ?? _begin(GoRouterState.of(context).uri.queryParameters);
  }

  /// Takes up what was being written when the phone ended the app behind the
  /// camera, with the photo if there is one.
  Draft? _resume() {
    final PhotoErrand(:draft, :photo) =
        ref.read(photoErrandProvider) ?? const PhotoErrand(userId: '');
    if (draft == null) return null;
    final errands = ref.read(photoErrandProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) => errands.done());
    _words.text = draft.text('words');
    _hour.value = SkyStrip.clampHour(draft.real('hour', 7));
    final left = Draft.fromJson(draft, trekOf: (id) => ref.read(trekByIdProvider(id)));
    _isDayChosen = draft.flag('dayChosen');
    if (photo == null) return left;
    // The one it replaces is nobody's any more.
    if (left.photo case final old?) _photos.forget(old);
    return left.copyWith(picture: Picture.photo, photo: photo);
  }

  /// Starts from what the link already knows: `/compose?kind=buddy&from=Pune`.
  Draft _begin(Map<String, String> known) {
    final trek = known['trek'] == null ? null : ref.read(trekByIdProvider(known['trek']!));
    if (trek != null) _hour.value = SkyStrip.clampHour(trek.scene.hour);
    return Draft(
      kind: PostKind.values.asNameMap()[known['kind']] ?? PostKind.story,
      trek: trek,
      air: trek?.scene.air ?? Air.clear,
      plan: BuddyPlan(
        fromCity: known['from'] ?? ref.read(currentUserProvider)?.city ?? '',
        date: _likelyDay(trek),
        seats: 2,
        mode: BuddyPlan.modes.first,
      ),
    );
  }

  /// When they would leave for [trek]: the day before the batch they have
  /// booked for themselves starts, or else the next Saturday.
  DateTime _likelyDay(Trek? trek) {
    final today = ref.read(todayProvider);
    for (final trip in ref.read(myTripsProvider)) {
      if (trip.trek.id == trek?.id &&
          trip.bookerGoes &&
          trip.isAhead(today) &&
          trip.daysToGo(today) > 0) {
        return trip.batch.start.plusDays(-1);
      }
    }
    return nextSaturday(today);
  }

  @override
  void dispose() {
    if (!_shared) _forgetPhoto();
    _words.dispose();
    _typing.dispose();
    _sunrise.dispose();
    _sending.dispose();
    _hour.dispose();
    super.dispose();
  }

  /// Nobody needs a copy of a photo that was never shared.
  void _forgetPhoto() {
    if (_begun?.photo case final photo?) _photos.forget(photo);
  }

  void _change(Draft draft) => setState(() => _begun = draft);

  void _setHour(double hour) {
    _sunrise.stop();
    _ticks.pass(hour);
    _hour.value = hour;
  }

  Future<void> _pickTrek() async {
    _typing.unfocus();
    final plan = _draft.kind == PostKind.buddy;
    final trek = await pickTrek(
      context,
      title: plan ? 'Where are you going?' : 'Which trek?',
      // Nobody should find company for a trail that is shut.
      where: plan ? (trek) => !trek.isClosed : null,
    );
    if (trek == null || !mounted) return;
    _change(
      _draft.copyWith(
        trek: trek,
        air: trek.scene.air,
        picture: _draft.hasPhoto ? Picture.photo : Picture.painted,
        plan: _isDayChosen ? null : _draft.plan.but(date: _likelyDay(trek)),
      ),
    );
    _to = SkyStrip.clampHour(trek.scene.hour);
    if (Motion.reduced(context)) {
      _hour.value = _to;
    } else {
      _from = (_to - 7).clamp(SkyStrip.first, SkyStrip.last);
      _sunrise.forward(from: 0);
    }
  }

  Future<void> _changePicture() async {
    _typing.unfocus();
    final choice = await askForPicture(context, _draft);
    if (!mounted) return;
    switch (choice) {
      case PictureChoice.paint:
        _paint();
      case PictureChoice.gallery:
        await _addPhoto(camera: false);
      case PictureChoice.camera:
        await _addPhoto(camera: true);
      case PictureChoice.none:
        _change(_draft.copyWith(picture: Picture.none));
      case null:
    }
  }

  void _paint() {
    if (!mounted) return;
    _change(_draft.copyWith(picture: Picture.painted));
    if (_draft.trek == null) _pickTrek();
  }

  /// The camera or the gallery is open, or the phone still makes the photo
  /// smaller. A post that went off now would go without it.
  bool _isPhotoComing = false;

  Future<void> _addPhoto({required bool camera}) async {
    if (_isPhotoComing) return;
    setState(() => _isPhotoComing = true);
    final errands = ref.read(photoErrandProvider.notifier)
      ..leave(
        draft: {
          ..._draft.toJson(),
          'words': _words.text,
          'hour': _hour.value,
          'dayChosen': _isDayChosen,
        },
      );
    final answer = await _photos.take(camera: camera);
    errands.done();
    if (!mounted) {
      // The page is gone, and the copy would stay for ever.
      if (answer case PhotoPicked(:final path)) _photos.forget(path);
      return;
    }
    setState(() => _isPhotoComing = false);
    switch (answer) {
      case PhotoPicked(:final path):
        _forgetPhoto();
        _change(_draft.copyWith(picture: Picture.photo, photo: path));
      case PhotoRefused(:final camera):
        if (context.mounted) {
          await explainRefusal(
            context,
            camera: camera,
            onSettings: Geolocator.openAppSettings,
            onPaint: _paint,
          );
        }
      case PhotoFailed():
        showToast(context, 'That photo could not be opened. Try another one.');
      case PhotoNone():
    }
  }

  Future<void> _pickCity() async {
    _typing.unfocus();
    final city = await askForCity(context, _draft.plan.fromCity);
    if (city != null && mounted) _change(_draft.copyWith(plan: _draft.plan.but(fromCity: city)));
  }

  Future<void> _pickDate() async {
    _typing.unfocus();
    final today = ref.read(todayProvider);
    final day = await pickDay(
      context,
      question: 'When are you leaving?',
      from: today,
      until: today.plusDays(365),
      today: today,
      picked: _draft.plan.date,
    );
    if (day == null || !mounted) return;
    _isDayChosen = true;
    _change(_draft.copyWith(plan: _draft.plan.but(date: day)));
  }

  /// Where the app was when the post went off.
  late String _here;

  /// Opens whatever is still missing, or shares the post.
  void _share() {
    if (_words.text.trim().isEmpty) {
      showToast(context, 'Write something first.');
      _typing.requestFocus();
      return;
    }
    if (_draft.kind == PostKind.buddy && _draft.plan.fromCity.isEmpty) {
      _pickCity();
      return;
    }
    if (_draft.kind == PostKind.buddy && _draft.trek == null) {
      _pickTrek();
      return;
    }
    _typing.unfocus();
    final post = attempt(
      context,
      () =>
          _draft.shareWith(ref.read(postsProvider.notifier), words: _words.text, hour: _hour.value),
    );
    if (post == null) return;
    Haptics.strike();
    if (post.photo == null) _forgetPhoto();
    _shared = true;
    setState(() => _done = true);
    _here = GoRouter.of(context).state.uri.path;
    ref.read(justSharedProvider.notifier).send(post.id);
    Motion.reduced(context) ? _arrive() : _sending.forward();
  }

  void _arrive() {
    if (!mounted) return;
    if (GoRouter.of(context).state.uri.path != _here) {
      // A reminder was opened while the post was on its way, and stays. This
      // page goes on once it is seen again: what is covered does not move.
      _sending.forward(from: .9);
      return;
    }
    context.go(Routes.campfire);
  }

  Future<void> _askToLeave() async {
    final leave = await showTrailSheet<bool>(
      context,
      title: 'Leave without sharing?',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What you wrote is not kept.', style: Type.body.soft(sheet)),
          const SizedBox(height: 20),
          SunButton(label: 'Keep writing', onPressed: () => Navigator.of(sheet).pop(false)),
          const SizedBox(height: 10),
          QuietButton(
            label: 'Leave',
            danger: true,
            expand: true,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
        ],
      ),
    );
    if (!(leave ?? false) || !mounted) return;
    setState(() => _done = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final voice = ref.watch(voiceProvider);
    final title = switch (_draft.kind) {
      PostKind.story => 'Tell a story',
      PostKind.question => 'Ask something',
      PostKind.buddy => 'Find company',
    };
    if (voice != Voice.open && !_done) {
      return TrailPage(title: 'Share at the campfire', children: [VoiceNote(voice)]);
    }
    return ValueListenableBuilder(
      valueListenable: _words,
      builder: (context, words, page) => PopScope(
        canPop: _done || (words.text.trim().isEmpty && !_draft.hasPhoto),
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _askToLeave();
        },
        child: page!,
      ),
      child: SendOff(
        progress: _sending,
        card: _card,
        child: TrailPage(
          title: title,
          spacing: 20,
          bottom: SunButton(
            label: switch (_draft.kind) {
              PostKind.story => 'Share it at the fire',
              PostKind.question => 'Ask at the fire',
              PostKind.buddy => 'Share the plan',
            },
            busy: _isPhotoComing,
            onPressed: _done ? null : _share,
          ),
          children: [
            Segments(
              options: {
                PostKind.story.name: 'Story',
                PostKind.question.name: 'Question',
                PostKind.buddy.name: 'Buddy plan',
              },
              value: _draft.kind.name,
              onChanged: (name) {
                final kind = PostKind.values.byName(name);
                // A closed trek can be remembered, but not travelled to.
                final shut = kind == PostKind.buddy && (_draft.trek?.isClosed ?? false);
                _change(shut ? _withoutTrek(kind) : _draft.copyWith(kind: kind));
              },
            ),
            SendOffCard(
              key: _card,
              progress: _sending,
              child: ComposeCard(
                draft: _draft,
                words: _words,
                typing: _typing,
                picture: PictureDesk(
                  draft: _draft,
                  hour: _hour,
                  onHour: _setHour,
                  onAir: (air) => _change(_draft.copyWith(air: air)),
                  onPickTrek: _draft.trek == null ? _pickTrek : _paint,
                  onChange: _changePicture,
                  onPhoto: _changePicture,
                ),
                onPickTrek: _pickTrek,
                onPickCity: _pickCity,
                onPickDate: _pickDate,
                onPlan: (plan) => _change(_draft.copyWith(plan: plan)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Draft _withoutTrek(PostKind kind) =>
      Draft(kind: kind, photo: _draft.photo, picture: _draft.picture, plan: _draft.plan);
}
