import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/hold_still.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/rolling_number.dart';
import '../../core/phone/screen_light.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../data/live/position_source.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'code_pad.dart';
import 'leader_batches.dart';
import 'leave.dart';
import 'pass_camera.dart';
import 'scan_card.dart';
import 'scan_desk.dart';
import 'stone_window.dart';

/// Checks people in by the pass on their phone. Keeps looking after every pass,
/// so a queue goes through without a tap.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  late final PassCamera _camera = ref.read(passCameraProvider)();
  late final AppLifecycleListener _life;

  ScanOutcome? _outcome;
  int _turn = 0;
  bool _typing = false, _wasHidden = false;

  /// The passes in view right now, and when each was last seen. They are seen many
  /// times a second and must count once, until they have been gone for a moment.
  /// Two phones side by side are seen in turn.
  final _inView = <String, DateTime>{};

  static const _goneAfter = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _camera.start();
    // The phone's own question whether the camera may be used covers the page for
    // a moment too. Starting again after that would ask again, and so for ever.
    _life = AppLifecycleListener(
      onHide: () {
        _wasHidden = true;
        _camera.stop();
      },
      onResume: () {
        if (_wasHidden) _camera.resume();
        _wasHidden = false;
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    _camera.dispose();
    super.dispose();
  }

  void _seen(String raw) {
    final now = ref.read(clockProvider)();
    _inView.removeWhere((_, seenAt) => now.difference(seenAt) >= _goneAfter);
    final isStillThere = _inView.containsKey(raw);
    // One that comes up while a code is typed counts as soon as the keys are gone.
    if (_typing && !isStillThere) return;
    _inView[raw] = now;
    if (isStillThere || !mounted) return;
    _take(attempt(context, () => ref.read(scanDeskProvider).read(raw)));
  }

  /// [dark] is a place inside the screen's own theme, so that the sheet does not
  /// open white at five in the morning.
  Future<void> _type(BuildContext dark) async {
    _typing = true;
    final code = await askForCode(dark);
    _typing = false;
    if (code == null || !mounted) return;
    final outcome = attempt(context, () => ref.read(scanDeskProvider).type(code));
    // Their pass may be before the camera all the same, and has just counted.
    if (outcome case ScanOutcome(:final booking?, :final batch?)) {
      _inView[BoardingPass.of(booking, batch).encode()] = ref.read(clockProvider)();
    }
    _take(outcome);
  }

  void _take(ScanOutcome? outcome) {
    if (outcome == null) return;
    switch (outcome.kind) {
      case ScanKind.here:
        Haptics.land();
      case ScanKind.alreadyHere:
        Haptics.tap();
      case _:
        Haptics.strike();
    }
    setState(() {
      _outcome = outcome;
      _turn++;
    });
  }

  @override
  Widget build(BuildContext context) => ScreenLight(
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: TrailTheme.overScene,
      // The camera is dark whatever the phone's theme.
      child: Theme(
        data: TrailTheme.dark,
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, box) {
              final top = MediaQuery.paddingOf(context).top + 70;
              final height = math.min(box.maxHeight * .37, box.maxWidth * .84);
              final window = Rect.fromLTWH(
                (box.maxWidth - height * .8) / 2,
                top,
                height * .8,
                height,
              );
              return ValueListenableBuilder(
                valueListenable: _camera.state,
                builder: (context, state, _) => Stack(
                  children: [
                    if (state.trouble == null)
                      Positioned.fill(
                        child: _camera.view(window: window, onCode: _seen),
                      ),
                    Positioned.fill(
                      child: StoneWindow(
                        window: window,
                        turn: _turn,
                        paint: _outcome == null ? null : paintFor(_outcome!.kind),
                      ),
                    ),
                    if (state.trouble != null && _outcome == null)
                      Positioned.fromRect(
                        rect: window,
                        child: const Icon(Icons.no_photography_outlined, size: 54),
                      ),
                    _Top(torch: state.torch, onTorch: _camera.switchTorch),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: window.bottom + 4,
                      bottom: 0,
                      // Names to tick off come and go with every pass.
                      child: HoldStill(
                        of: _turn,
                        child: SingleChildScrollView(
                          key: ValueKey(_turn),
                          padding: Space.pageOf(context)
                              .copyWith(top: 22, bottom: MediaQuery.paddingOf(context).bottom + 20),
                          child: _outcome == null
                              ? _Waiting(trouble: state.trouble, onType: () => _type(context))
                              : _Passed(outcome: _outcome!, onType: () => _type(context)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// What the last pass said, and the way on.
class _Passed extends ConsumerWidget {
  const _Passed({required this.outcome, required this.onType});

  final ScanOutcome outcome;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(scannedBatchProvider);
    final all = today == null ? 0 : ref.watch(headsProvider(today.id));
    final isEveryone = all > 0 && ref.watch(groupProvider(today!.id)).length == all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScanCard(outcome: outcome),
        const SizedBox(height: 18),
        if (isEveryone && outcome.isHere)
          SunButton(
            label: 'That was the last one',
            icon: Icons.check_rounded,
            onPressed: () => leaveTool(context),
          )
        else
          _TypeInstead(onType: onType),
      ],
    );
  }
}

class _Top extends ConsumerWidget {
  const _Top({required this.torch, required this.onTorch});

  final bool? torch;
  final VoidCallback onTorch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(scannedBatchProvider);
    final here = today == null ? 0 : ref.watch(groupProvider(today.id)).length;
    final all = today == null ? 0 : ref.watch(headsProvider(today.id));
    final style = Type.heading.ink(context);
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: Space.sideOf(context),
      right: Space.sideOf(context),
      child: Row(
        children: [
          RoundAction(
            icon: Icons.arrow_back_rounded,
            label: 'Back',
            onScene: true,
            onPressed: () => leaveTool(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Center(
              child: today == null
                  ? Text('No batch today', style: style, textAlign: TextAlign.center)
                  // Between two buttons, large letters have to give a little.
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RollingNumber(
                        here,
                        style: style,
                        suffix: ' of $all are here',
                        suffixStyle: style,
                        semanticsLabel: '$here of $all are here',
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 8),
          if (torch case final on?)
            RoundAction(
              icon: on ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
              label: on ? 'Torch off' : 'Torch on',
              active: on,
              onScene: true,
              onPressed: onTorch,
            )
          else
            const SizedBox(width: 46),
        ],
      ),
    );
  }
}

/// Before the first pass: what to do, or why there is no picture.
class _Waiting extends ConsumerWidget {
  const _Waiting({required this.trouble, required this.onType});

  final CameraTrouble? trouble;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, text) = switch (trouble) {
      null => (
        'Hold their pass inside the stone',
        ref.watch(scannedBatchProvider) == null
            ? 'You have no batch today. You can see who a pass belongs to, and nobody is checked in.'
            : 'It works without a signal: every pass carries its own check, and the roster is on '
                  'this phone.',
      ),
      CameraTrouble.refused => (
        'The camera is switched off for this app',
        'Allow it in the settings of your phone, or type the code under the QR. Both check '
            'people in.',
      ),
      CameraTrouble.missing => (
        'No camera here that reads codes',
        'Type the code under the QR instead. It checks people in just the same.',
      ),
      CameraTrouble.failed => (
        'The camera does not start',
        'Another app may be using it. Close that one and come back, or type the code under the QR.',
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Type.title.ink(context), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(text, style: Type.body.soft(context), textAlign: TextAlign.center),
        const SizedBox(height: 22),
        if (trouble == null)
          _TypeInstead(onType: onType)
        else
          SunButton(label: 'Type the code', icon: Icons.dialpad_rounded, onPressed: onType),
        if (trouble == CameraTrouble.refused) ...[
          const SizedBox(height: 10),
          QuietButton(
            label: 'Open settings',
            expand: true,
            onPressed: () => ref.read(positionSourceProvider).openSettings(GpsTrouble.blocked),
          ),
        ],
      ],
    );
  }
}

class _TypeInstead extends StatelessWidget {
  const _TypeInstead({required this.onType});

  final VoidCallback onType;

  @override
  Widget build(BuildContext context) => QuietButton(
    label: 'Type a code instead',
    icon: Icons.dialpad_rounded,
    expand: true,
    onPressed: onType,
  );
}
