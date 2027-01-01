import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/live/position_source.dart';
import '../../data/store/settings.dart';
import '../../domain/domain.dart';
import 'sos_words.dart';

/// Before the call: one red button, and 112 beside it.
class SosReady extends StatelessWidget {
  const SosReady({
    required this.onHeld,
    required this.reason,
    required this.onReason,
    required this.fix,
    super.key,
  });

  /// Gets the middle of the button, on the screen.
  final ValueChanged<Offset> onHeld;

  /// What happened, if they had a moment to say.
  final IncidentKind? reason;
  final ValueChanged<IncidentKind?> onReason;
  final Fix? fix;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final ring = (screen.height * .31).clamp(196.0, 272.0);
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                TrailBar(
                  title: 'SOS',
                  actions: [
                    RoundAction(
                      icon: Icons.contact_phone_outlined,
                      label: 'All helplines',
                      onPressed: () => context.push(Routes.helplines),
                    ),
                  ],
                ),
                SliverPadding(
                  padding: Space.page,
                  sliver: SliverList.list(
                    children: [
                      const SizedBox(height: 4),
                      SosHold(size: ring, onHeld: onHeld),
                      const SizedBox(height: 14),
                      const _WhoSees(),
                      const SizedBox(height: 8),
                      _PositionLine(fix),
                      const SizedBox(height: 22),
                      WhatHappened(picked: reason, onPicked: onReason),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const BottomDock(child: Call112()),
        ],
      ),
    );
  }
}

/// The one number that reaches a rescue. In the same place before and after the
/// call, so that a thumb finds it without looking.
class Call112 extends ConsumerWidget {
  const Call112({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drill = ref.watch(flagsProvider.select((flags) => flags.sosDrill));
    return SunButton(
      label: drill ? 'Call 112, only if it is real' : 'Call 112',
      icon: Icons.call_rounded,
      onPressed: () => Outside.call(context, '112'),
    );
  }
}

/// The red button, with words that follow the thumb: how long to hold, how long
/// is left, and, when it was let go too early, that nothing has happened.
class SosHold extends StatefulWidget {
  const SosHold({required this.onHeld, this.size = 272, super.key});

  /// Gets the middle of the button, on the screen.
  final ValueChanged<Offset> onHeld;
  final double size;

  @override
  State<SosHold> createState() => _SosHoldState();
}

enum _Grip { none, holding, letGo }

class _SosHoldState extends State<SosHold> with SingleTickerProviderStateMixin {
  static const _seconds = 3;

  /// Runs beside the ring, which keeps its own time, to count the seconds.
  late final _count = AnimationController(
    vsync: this,
    duration: const Duration(seconds: _seconds),
    reverseDuration: Motion.settle,
  );
  final _ring = GlobalKey();
  var _grip = _Grip.none;
  bool _sent = false;

  void _down() {
    _sent = false;
    _count.forward(from: 0);
    setState(() => _grip = _Grip.holding);
  }

  void _up() {
    if (!mounted) return;
    _count.reverse();
    if (!_sent) setState(() => _grip = _Grip.letGo);
  }

  void _held() {
    _sent = true;
    _count.value = 0;
    setState(() => _grip = _Grip.none);
    final ring = _ring.currentContext!.findRenderObject()! as RenderBox;
    widget.onHeld(ring.localToGlobal(ring.size.center(Offset.zero)));
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  static const _askWords = 'Hold for three seconds to call for help';

  /// Large, but never so large that they push the button off the screen.
  Widget _words(String words) => MediaQuery.withClampedTextScaling(
    key: ValueKey(words),
    maxScaleFactor: 1.15,
    child: Text(
      words,
      textAlign: TextAlign.center,
      style: (widget.size < 220 ? Type.title : Type.display).ink(context),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final words = switch (_grip) {
      _Grip.none => _askWords,
      _Grip.holding => 'Keep holding',
      _Grip.letGo => 'You let go. Nothing was sent.',
    };
    return Column(
      children: [
        Semantics(
          liveRegion: true,
          label: words,
          excludeSemantics: true,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // The longest words hold the place, so that the button never
              // moves away from under a thumb.
              Visibility.maintain(visible: false, child: _words(_askWords)),
              AnimatedSwitcher(
                duration: Motion.quick,
                transitionBuilder: plainFade,
                child: _words(words),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Listener(
          key: _ring,
          onPointerDown: (_) => _down(),
          onPointerUp: (_) => _up(),
          onPointerCancel: (_) => _up(),
          child: HoldToConfirm(
            size: widget.size,
            semanticsLabel: 'Send an SOS. Sighted people hold this for three seconds',
            onConfirmed: _held,
            child: AnimatedBuilder(
              animation: _count,
              builder: (context, _) {
                final left = (_seconds * (1 - _count.value)).ceil();
                final holding = _count.value > 0 && _count.status == AnimationStatus.forward;
                final white = context.palette.night ? context.palette.ground : Colors.white;
                return Text(
                  holding ? '${math.max(1, left)}' : 'SOS',
                  textScaler: TextScaler.noScaling,
                  style: Type.figure(
                    widget.size * (holding ? .40 : .24),
                    weight: 740,
                    width: holding ? 78 : 100,
                  ).copyWith(color: white),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Who gets to know, and what this button cannot do.
class _WhoSees extends ConsumerWidget {
  const _WhoSees();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leader = ref.watch(myLeaderProvider);
    final who = leader == null
        ? 'The admin sees'
        : '${leader.firstName}, who leads you, and the admin see';
    return Text.rich(
      TextSpan(
        text: '$who it in the app, on this phone. ',
        children: [
          TextSpan(
            text: 'It does not call a rescue. 112 does.',
            style: Type.bodyStrong.ink(context),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: Type.body.soft(context),
    );
  }
}

class _PositionLine extends StatelessWidget {
  const _PositionLine(this.fix);

  final Fix? fix;

  @override
  Widget build(BuildContext context) => Text(
    fix == null
        ? 'This phone has no position yet. It can follow later.'
        : 'Your position goes with it, to within ${fix!.accuracyM.ceil()} m.',
    textAlign: TextAlign.center,
    style: Type.small.soft(context),
  );
}

/// What is wrong, in one tap. Never in the way: help is called without it.
class WhatHappened extends StatelessWidget {
  const WhatHappened({required this.picked, required this.onPicked, super.key});

  final IncidentKind? picked;
  final ValueChanged<IncidentKind?> onPicked;

  static const _kinds = [
    (IncidentKind.injury, Icons.personal_injury_outlined),
    (IncidentKind.altitude, Icons.landscape_outlined),
    (IncidentKind.lost, Icons.not_listed_location_outlined),
    (IncidentKind.weather, Icons.thunderstorm_outlined),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('What happened?', style: Type.heading.ink(context)),
      const SizedBox(height: 2),
      Text('Only if you have a moment.', style: Type.small.soft(context)),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (kind, icon) in _kinds)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: PickChip(
                label: kind.label,
                icon: icon,
                picked: picked == kind,
                onTap: () => onPicked(picked == kind ? null : kind),
              ),
            ),
        ],
      ),
    ],
  );
}
