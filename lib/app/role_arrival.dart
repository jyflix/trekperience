import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../common/open_route.dart';
import '../common/role_scene.dart';
import '../core/motion/ascend.dart';
import '../core/motion/celebrate.dart';
import '../core/motion/fade.dart';
import '../core/motion/motion.dart';
import '../core/motion/travel.dart';
import '../core/scenery/diorama.dart';
import '../core/theme/palette.dart';
import '../core/theme/space.dart';
import '../core/theme/theme.dart';
import '../core/theme/type.dart';
import '../core/ui/controls.dart';
import '../core/ui/milestone.dart';
import '../core/ui/scene_header.dart';
import '../core/ui/snug_text.dart';
import '../data/store/treks.dart';
import '../data/store/users.dart';
import '../domain/domain.dart';
import 'routes.dart';

/// Remembers what someone's cap was painted before, so the arrival screen can
/// paint over it.
final roleChangeProvider = NotifierProvider<RoleChange, Role?>(RoleChange.new);

class RoleChange extends Notifier<Role?> {
  @override
  Role? build() => null;

  void from(Role role) => state = role;
}

/// Someone's role just changed. Their milestone gets its new cap, the flags
/// come down, and the screen says what is open to them now.
class RoleArrivalScreen extends ConsumerStatefulWidget {
  const RoleArrivalScreen({this.trekId, super.key});

  /// The trek somebody became a member for. Offered before anything else.
  final String? trekId;

  @override
  ConsumerState<RoleArrivalScreen> createState() => _RoleArrivalScreenState();
}

class _RoleArrivalScreenState extends ConsumerState<RoleArrivalScreen> {
  late Role _cap = ref.read(roleChangeProvider) ?? ref.read(roleProvider);
  bool _painted = false;
  final _timers = <Timer>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_painted) return;
    if (Motion.reduced(context)) {
      // Nothing is painted over, so there is nothing to wait for.
      _stop();
      _cap = ref.read(roleProvider);
      _painted = true;
    } else if (_timers.isEmpty) {
      _timers
        ..add(
          Timer(const Duration(milliseconds: 950), () {
            setState(() => _cap = ref.read(roleProvider));
            Haptics.tap();
          }),
        )
        ..add(
          Timer(const Duration(milliseconds: 1900), () {
            setState(() => _painted = true);
            Haptics.strike();
          }),
        );
    }
  }

  void _stop() {
    for (final timer in _timers) {
      timer.cancel();
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  /// On to the trek they came for.
  void _book() {
    final router = GoRouter.of(context)..pop();
    goOnToBooking(router, widget.trekId!);
  }

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final role = ref.watch(roleProvider);
    final user = ref.watch(currentUserProvider);
    final size = MediaQuery.sizeOf(context);
    // Large letters need the room for what is said.
    final view = size.height * (hasLargeLetters(context) ? .34 : .5);
    return AnnotatedRegion(
      value: TrailTheme.overScene,
      child: Scaffold(
        backgroundColor: c.surface,
        body: Stack(
          children: [
            SizedBox(
              height: view + 30,
              width: size.width,
              child: TiltBuilder(
                builder: (_, tilt) => Diorama(scene: role.scene, shift: tilt),
              ),
            ),
            // Always in its place: a child that comes in between makes a Stack
            // build everything after it anew, and the stone would rise twice.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _painted ? PrayerFlags(height: size.height * .2) : const SizedBox.shrink(),
            ),
            Positioned(
              top: view - RidgeEdge.height + 2,
              left: 0,
              right: 0,
              child: RidgeEdge(color: c.surface, seed: role.scene.seed),
            ),
            Column(
              children: [
                SizedBox(
                  height: view - 12,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Ascend(
                      rise: 90,
                      duration: const Duration(milliseconds: 900),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RoadStone(
                          cap: _cap.cap,
                          width: 168,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                user?.initials ?? '',
                                style: Type.figure(54, weight: 700).copyWith(color: StonePaint.ink),
                              ),
                              const SizedBox(height: 6),
                              AnimatedSwitcher(
                                duration: Motion.settle,
                                transitionBuilder: plainFade,
                                child: SnugText(
                                  _cap.label,
                                  key: ValueKey(_cap),
                                  lines: null,
                                  align: TextAlign.center,
                                  style: Type.heading.copyWith(color: StonePaint.ink),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: c.surface,
                    child: SafeArea(
                      top: false,
                      minimum: const EdgeInsets.only(bottom: 16),
                      child: _painted
                          ? _Opened(
                              role: role,
                              name: user?.firstName ?? '',
                              wanted: ref.watch(trekByIdProvider(widget.trekId ?? ''))?.name,
                              onStart: _leave,
                              onBook: _book,
                            )
                          : const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
            if (_painted) const Positioned.fill(child: PetalFall()),
          ],
        ),
      ),
    );
  }
}

class _Opened extends StatelessWidget {
  const _Opened({
    required this.role,
    required this.name,
    required this.onStart,
    required this.onBook,
    this.wanted,
  });

  final Role role;
  final String name;

  /// The name of the trek they came for.
  final String? wanted;
  final VoidCallback onStart, onBook;

  static const _opens = {
    Role.explorer: [
      (Icons.explore_rounded, 'Look through every trek'),
      (Icons.school_rounded, 'Learn the basics'),
    ],
    Role.member: [
      (Icons.confirmation_number_rounded, 'Book a seat on any batch'),
      (Icons.hiking_rounded, 'Track your walk and keep a journal'),
      (Icons.local_fire_department_rounded, 'Post and plan at the campfire'),
    ],
    Role.leader: [
      (Icons.qr_code_scanner_rounded, 'Check people in by their pass'),
      (Icons.favorite_rounded, 'Log health rounds and headcounts'),
      (Icons.emergency_rounded, 'Answer incidents in your batch'),
    ],
    Role.organiser: [
      (Icons.calendar_month_rounded, 'Open batches and set prices'),
      (Icons.map_rounded, 'List a trek of your own'),
      (Icons.payments_rounded, 'Assign leaders and follow payouts'),
    ],
    Role.admin: [
      (Icons.fact_check_rounded, 'Decide who leads and what is listed'),
      (Icons.health_and_safety_rounded, 'Run the safety desk'),
      (Icons.groups_rounded, 'Look after people and posts'),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final article = switch (role) {
      Role.explorer || Role.organiser || Role.admin => 'an',
      _ => 'a',
    };
    final onwards = wanted == null
        ? SunButton(label: 'Start', onPressed: onStart)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SunButton(label: 'Book $wanted', onPressed: onBook),
              const SizedBox(height: 10),
              QuietButton(label: 'Not now', expand: true, onPressed: onStart),
            ],
          );
    // Two buttons in large letters would cover the very news they follow from.
    final follows = wanted != null && hasLargeLetters(context);
    return Padding(
      padding: Space.pageOf(context).copyWith(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: Ascend.all([
                  Semantics(
                    liveRegion: true,
                    child: SnugText(
                      '$name, you are $article ${role.label.toLowerCase()} now',
                      lines: null,
                      style: Type.display.ink(context),
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final (icon, text) in _opens[role]!)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        children: [
                          Icon(icon, size: 22, color: c.inkSoft),
                          const SizedBox(width: 13),
                          Expanded(child: Text(text, style: Type.body.ink(context))),
                        ],
                      ),
                    ),
                  if (follows) Padding(padding: const EdgeInsets.only(top: 6), child: onwards),
                ]),
              ),
            ),
          ),
          if (!follows) Ascend(order: 6, child: onwards),
        ],
      ),
    );
  }
}
