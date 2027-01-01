import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/position_source.dart';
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

  Fix? _found;
  bool _looking = false;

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
    // Quietly, without asking for anything: nothing may stand between a person
    // and the button. Help is never kept waiting for this.
    _look();
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  /// The best position there is: from a real walk, else the one just found.
  Fix? get _fix {
    final live = ref.read(myLiveTrekProvider);
    return (live.isOn && !live.simulated ? live.fix : null) ?? _found;
  }

  Future<void> _look({bool ask = false}) async {
    if (_looking) return;
    _looking = true;
    if (ask) setState(() => _cameBackEmpty = false);
    final gps = ref.read(positionSourceProvider);
    final trouble = ask ? await gps.prepare() : null;
    final fix = trouble == null ? await gps.current(ask: ask) : null;
    if (!mounted) return;
    setState(() {
      _looking = false;
      _found = fix ?? _found;
      _trouble = trouble;
      _cameBackEmpty = ask && fix == null;
    });
    if (fix != null) _sendPosition(fix, always: ask);
  }

  /// Adds a position to a call that went out without one, or a newer one when
  /// they asked for it.
  void _sendPosition(Fix fix, {required bool always}) {
    final call = ref.read(mySosProvider);
    if (call == null || (call.hasPosition && !always)) return;
    attempt(
      context,
      () => ref
          .read(incidentsProvider.notifier)
          .raise(
            kind: IncidentKind.sos,
            lat: fix.lat,
            lng: fix.lng,
            altitudeM: fix.altitudeM?.round(),
            note: 'Position found, to within ${fix.accuracyM.ceil()} m.',
          ),
    );
  }

  void _raise(Offset button) {
    // Held twice, or held by somebody whose call is still open: one call.
    if (_burst.isAnimating || ref.read(mySosProvider) != null) return;
    final live = ref.read(myLiveTrekProvider);
    final real = live.isOn && !live.simulated;
    final fix = _fix;
    final call = attempt(
      context,
      () => ref
          .read(incidentsProvider.notifier)
          .raise(
            kind: IncidentKind.sos,
            trekId: real ? live.trekId : null,
            lat: fix?.lat,
            lng: fix?.lng,
            altitudeM: real ? live.altitudeM : fix?.altitudeM?.round(),
            note: [
              ?_reason?.label,
              // The desk has to know that nobody is on a mountain.
              if (live.isOn && live.simulated) 'Raised during a simulated walk',
            ].join('. '),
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
    // A real walk moves on while the page is open.
    ref.watch(
      myLiveTrekProvider.select(
        (l) => l.isOn && !l.simulated ? ((l.km * 10).round(), l.altitudeM, l.fix?.at) : null,
      ),
    );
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
              child: SosReady(
                onHeld: _raise,
                reason: _reason,
                onReason: (kind) => setState(() => _reason = kind),
                fix: _fix,
              ),
            ),
          ),
        if (isRaised)
          SosRaised(
            call: call,
            at: Whereabouts.of(
              live: ref.read(myLiveTrekProvider),
              trek: call.trekId == null ? null : ref.watch(trekByIdProvider(call.trekId!)),
              fix: _fix,
            ),
            isFresh: _isFresh,
            position: _FindPosition(
              known: call.hasPosition,
              looking: _looking,
              cameBackEmpty: _cameBackEmpty,
              trouble: _trouble,
              onLook: () => _look(ask: true),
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
      GpsTrouble.weak || null => 'No position found. Say where you are in words.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cameBackEmpty)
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
            if (trouble case final trouble? when cameBackEmpty && trouble != GpsTrouble.denied)
              QuietButton(label: 'Open settings', onPressed: () => onSettings(trouble)),
          ],
        ),
      ],
    );
  }
}
