import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/position_source.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../data/store/settings.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'drill_band.dart';
import 'sos_flare.dart';
import 'sos_raised.dart';
import 'sos_ready.dart';
import 'sos_words.dart';

/// Calling for help. Works for anyone, signed in or not. It tells the people in
/// the app; the call to a rescue is always made by the person, on 112.
class SosScreen extends ConsumerStatefulWidget {
  const SosScreen({super.key});

  @override
  ConsumerState<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends ConsumerState<SosScreen> with SingleTickerProviderStateMixin {
  late final _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// The call on show. Kept so that the page can still say how it ended.
  String? _callId;

  /// Raised on this page, not found here.
  bool _isFresh = false;
  IncidentKind? _reason;

  /// The red is still running out over the button. The page changes under it.
  bool _covered = false;
  Offset _button = Offset.zero;

  /// The best of what the phone has said since the page opened. The phone goes
  /// on looking for as long as it is.
  Fix? _found;
  StreamSubscription<Fix>? _eye;

  /// They asked for it themselves, and wait.
  bool _looking = false;

  /// Positions grow old while the page stands still, and a phone that gave none
  /// may have been given leave or a clear sky since.
  late final Timer _minutes;
  late final AppLifecycleListener _life;

  /// How the last search for a position ended, when it found none.
  GpsTrouble? _trouble;
  bool _cameBackEmpty = false;

  @override
  void initState() {
    super.initState();
    _callId = ref.read(mySosProvider)?.id;
    _burst.addListener(() {
      final covered = _burst.isAnimating && _burst.value < .38;
      if (covered != _covered) setState(() => _covered = covered);
    });
    _minutes = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_eye == null) _watch();
      setState(() {});
    });
    // Back from the phone's settings, perhaps with location switched on.
    _life = AppLifecycleListener(onResume: _watch);
    _watch();
  }

  @override
  void dispose() {
    _minutes.cancel();
    _life.dispose();
    _eye?.cancel();
    _burst.dispose();
    super.dispose();
  }

  /// The best position there is, however old: from a real walk, from the phone
  /// itself, or the one that went out with [call]. A walk that is paused stopped
  /// listening long ago, and a phone that was restarted remembers only the call.
  Fix? _fixFor(Incident? call) {
    final now = ref.read(clockProvider)();
    final kept = call == null ? null : Whereabouts.keptIn(call);
    // They may have walked on to fetch help, and the other has not.
    if (kept != null && call!.isAboutOthers) return kept;
    final live = ref.read(myLiveTrekProvider);
    final walked = live.isOn && !live.simulated ? live.fix : null;
    return Fix.better(Fix.better(walked, _found, now), kept, now);
  }

  /// Quietly, without asking for anything: nothing may stand between a person
  /// and the button. Help is never kept waiting for this.
  void _watch() {
    _eye?.cancel();
    _eye = ref
        .read(positionSourceProvider)
        .look()
        // No leave, or no sky. They can still ask for it themselves, and the
        // page looks again by itself once this has ended.
        .listen(_hear, onError: (Object _) {}, onDone: () => _eye = null);
  }

  void _hear(Fix fix) {
    if (!mounted) return;
    final now = ref.read(clockProvider)();
    setState(() {
      _found = Fix.better(_found, fix, now);
      if (!fix.isCurrentAt(now)) return;
      // What stood in the way no longer does.
      _cameBackEmpty = false;
      if (!fix.isRough) _trouble = null;
    });
    _keepPlace();
  }

  /// Looks because they said so, and may ask for leave to.
  Future<void> _look() async {
    if (_looking) return;
    setState(() {
      _looking = true;
      _cameBackEmpty = false;
    });
    final gps = ref.read(positionSourceProvider);
    final trouble = await gps.prepare().catchError((Object _) => GpsTrouble.off);
    // A rough position is better than none to whoever is looking for them.
    final fix = trouble == null || trouble == GpsTrouble.rough ? await gps.current() : null;
    if (!mounted) return;
    setState(() {
      _looking = false;
      _trouble = trouble;
      _cameBackEmpty = fix == null;
    });
    if (fix != null) {
      _hear(fix);
      _keepPlace(askedFor: fix);
    }
    _watch();
  }

  /// Keeps the position in an open call as new as the one on the page, so that
  /// both say the same. Only ever with one that can pass for where they are.
  ///
  /// A call about somebody else stays where it was raised, unless whoever holds
  /// the phone [askedFor] the position again.
  void _keepPlace({Fix? askedFor}) {
    final call = ref.read(mySosProvider);
    if (call == null || (call.isAboutOthers && call.hasPosition && askedFor == null)) return;
    final fix = call.isAboutOthers ? askedFor ?? _found : _fixFor(call);
    if (fix == null || !fix.isCurrentAt(ref.read(clockProvider)())) return;
    if (call.positionAt case final before? when call.hasPosition) {
      final isNewer = fix.at.difference(before) >= const Duration(minutes: 1);
      final isCloser =
          fix.at.isAfter(before) && fix.accuracyM * 2 <= (call.positionWithinM ?? double.infinity);
      if (!isNewer && !isCloser) return;
    }
    ref
        .read(incidentsProvider.notifier)
        .placeMe(
          call.id,
          lat: fix.lat,
          lng: fix.lng,
          at: fix.at,
          withinM: fix.accuracyM.ceil(),
          altitudeM: Whereabouts.heightOf(fix, ref.read(myLiveTrekProvider)),
        );
  }

  void _raise(Offset button) {
    if (_burst.isAnimating) return;
    // Somebody whose call is still open gets to see it, and not a second one.
    if (ref.read(mySosProvider) case final open?) return setState(() => _callId = open.id);
    final live = ref.read(myLiveTrekProvider);
    final now = ref.read(clockProvider)();
    final trek = live.trekId == null ? null : ref.read(trekByIdProvider(live.trekId!));
    final known = _fixFor(null);
    final fix = (known?.isCurrentAt(now) ?? false) ? known : null;
    final call = attempt(
      context,
      () => ref
          .read(incidentsProvider.notifier)
          .raise(
            kind: IncidentKind.sos,
            trekId: trek != null && Whereabouts.isOut(live, trek, now) ? trek.id : null,
            lat: fix?.lat,
            lng: fix?.lng,
            positionAt: fix?.at,
            positionWithinM: fix?.accuracyM.ceil(),
            altitudeM: fix == null ? null : Whereabouts.heightOf(fix, live),
            note: [
              if (_reason case final reason?) '${reason.label}.',
              // The desk has to know that nobody is on a mountain.
              if (live.isOn && live.simulated) 'Raised during a simulated walk.',
              if (known != null && fix == null) lastPlaceNote(known),
            ].join(' '),
          ),
    );
    if (call == null) return;
    setState(() {
      _callId = call.id;
      _isFresh = true;
      _button = button;
      _covered = !Motion.reduced(context);
    });
    if (_covered) _burst.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final call = _callId == null ? null : ref.watch(incidentByIdProvider(_callId!));
    final now = ref.watch(clockProvider)();
    // A real walk moves on while the page is open.
    ref
      ..watch(
        myLiveTrekProvider.select(
          (l) => l.isOn && !l.simulated ? ((l.km * 10).round(), l.altitudeM, l.fix?.at) : null,
        ),
      )
      ..listen(myLiveTrekProvider.select((l) => l.fix?.at), (_, _) => _keepPlace());
    final isRaised = call != null && !_covered;
    final page = Stack(
      children: [
        // The finger is still on the button when the page changes, so the
        // button stays in the tree, out of sight, until they let go of it.
        if (!isRaised || _isFresh)
          Offstage(
            offstage: isRaised,
            child: TickerMode(
              enabled: !isRaised,
              // A message is up here as well, and what is out of sight does not
              // fly along to the next page.
              child: HeroMode(
                enabled: !isRaised,
                child: SosReady(
                  onHeld: _raise,
                  reason: _reason,
                  onReason: (kind) => setState(() => _reason = kind),
                  fix: _fixFor(null),
                  now: now,
                ),
              ),
            ),
          ),
        if (isRaised)
          SosRaised(
            call: call,
            at: Whereabouts.of(
              live: ref.read(myLiveTrekProvider),
              now: now,
              trek: call.trekId == null ? null : ref.watch(trekByIdProvider(call.trekId!)),
              fix: _fixFor(call),
            ),
            isFresh: _isFresh,
            position: _FindPosition(
              known: call.hasPosition,
              looking: _looking,
              cameBackEmpty: _cameBackEmpty,
              trouble: _trouble,
              onLook: _look,
              onSettings: (trouble) => ref.read(positionSourceProvider).openSettings(trouble),
            ),
            onReason: (kind) => attemptDo(
              context,
              () => ref.read(incidentsProvider.notifier).addNote(call.id, kind.label),
            ),
            onAgain: () => setState(() {
              _callId = null;
              _isFresh = false;
              _reason = null;
            }),
          ),
      ],
    );
    return Stack(
      children: [
        DrillFrame(
          isDrill: call?.isDrill ?? ref.watch(flagsProvider.select((flags) => flags.sosDrill)),
          child: page,
        ),
        Positioned.fill(
          child: SosBurst(progress: _burst, from: _button),
        ),
      ],
    );
  }
}

/// Looks for a position when asked to, and says what stands in the way.
class _FindPosition extends StatelessWidget {
  const _FindPosition({
    required this.known,
    required this.looking,
    required this.cameBackEmpty,
    required this.trouble,
    required this.onLook,
    required this.onSettings,
  });

  final bool known, looking, cameBackEmpty;
  final GpsTrouble? trouble;
  final VoidCallback onLook;
  final ValueChanged<GpsTrouble> onSettings;

  @override
  Widget build(BuildContext context) {
    final words = switch (trouble) {
      GpsTrouble.off => 'Location is switched off on this phone.',
      GpsTrouble.denied => 'The app needs you to allow location. Try again and say yes.',
      GpsTrouble.blocked => 'Location is blocked for this app.',
      GpsTrouble.rough =>
        'The phone gives this app only a rough position. Switch on the precise location for it in '
            'the settings.',
      GpsTrouble.weak || null => 'No position found. Say where you are in words.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cameBackEmpty || trouble == GpsTrouble.rough)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              liveRegion: true,
              child: Text(words, style: Type.smallStrong.copyWith(color: context.palette.warn)),
            ),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            QuietButton(
              label: looking
                  ? 'Looking for your position'
                  : known
                  ? 'Find it again'
                  : 'Find my position',
              icon: Icons.my_location_rounded,
              onPressed: looking ? null : onLook,
            ),
            if (trouble case final trouble? when trouble != GpsTrouble.denied)
              QuietButton(label: 'Open settings', onPressed: () => onSettings(trouble)),
          ],
        ),
      ],
    );
  }
}
