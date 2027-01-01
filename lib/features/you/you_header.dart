import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/account_switcher.dart';
import '../../common/role_scene.dart';
import '../../core/motion/travel.dart';
import '../../core/scenery/diorama.dart';
import '../../core/scenery/light.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp, smoothstep;
import '../../core/scenery/scene_spec.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/scene_header.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../domain/domain.dart';
import 'turning_stone.dart';
import 'you_facts.dart';

/// Your milestone, planted in the country your role looks out on. Scrolling
/// shrinks it until it stands in the bar next to your name.
class YouHeader extends ConsumerWidget {
  const YouHeader({required this.user, super.key});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(clockProvider)();
    final screen = MediaQuery.sizeOf(context);
    final unread = ref.watch(unreadCountProvider);
    final open = (screen.height * .50).clamp(300.0, 430.0);
    final width = math.min(open * .435, screen.width * .46);
    return SliverPersistentHeader(
      pinned: true,
      delegate: _YouDelegate(
        scene: user.role.scene,
        hour: now.hour + now.minute / 60,
        top: MediaQuery.paddingOf(context).top,
        open: open,
        stoneWidth: width,
        ground: context.palette.ground,
        name: user.name,
        stone: _stone(context, ref, width),
        actions: [
          RoundAction(
            icon: Icons.notifications_none_rounded,
            label: 'Notifications',
            badge: unread,
            onScene: true,
            onPressed: () => context.push(Routes.notifications),
          ),
          const SizedBox(width: 8),
          RoundAction(
            icon: Icons.settings_outlined,
            label: 'Settings',
            onScene: true,
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
    );
  }

  Widget _stone(BuildContext context, WidgetRef ref, double width) {
    final role = user.role;
    final facts = ref.watch(youFactsProvider);
    final level = Level.fromXp(user.xp);
    final cap = Type.heading
        .vary(weight: 700, width: 104)
        .copyWith(fontSize: 20, color: role.onCap);
    return TurningStone(
      // A new account gets a fresh stone, which swings in again.
      key: ValueKey(user.id),
      cap: role.cap,
      width: width,
      seed: role.index + 2,
      onLongPress: () => showAccountSwitcher(context),
      frontLabel: '${user.name}, ${role.label}${user.city.isEmpty ? '' : ', ${user.city}'}',
      backLabel: [
        'Level: ${level.name}',
        for (final (what, value) in facts) '$what: $value',
      ].join(', '),
      frontCap: Text(role.label, style: cap),
      front: _Front(user: user),
      backCap: Text(level.name, style: cap),
      back: _Back(facts: facts),
    );
  }
}

class _Front extends StatelessWidget {
  const _Front({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final words = user.name.trim().split(RegExp(r'\s+'));
    final rest = words.skip(1).join(' ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          words.first,
          style: Type.hero
              .vary(weight: 740, width: words.first.length > 8 ? 88 : 104)
              .copyWith(fontSize: 34, color: StonePaint.ink),
        ),
        if (rest.isNotEmpty)
          Text(
            rest,
            style: Type.title
                .vary(weight: 620, width: rest.length > 12 ? 86 : 100)
                .copyWith(color: StonePaint.ink),
          ),
        if (user.city.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(user.city, style: Type.label.copyWith(color: StonePaint.inkSoft)),
        ],
      ],
    );
  }
}

/// Places and distances, the way the sides of a milestone list them.
class _Back extends StatelessWidget {
  const _Back({required this.facts});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 168,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (what, value)) in facts.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(what, style: Type.label.copyWith(color: StonePaint.inkSoft)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    style: Type.figure(23, weight: 700).copyWith(color: StonePaint.ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _YouDelegate extends SliverPersistentHeaderDelegate {
  const _YouDelegate({
    required this.scene,
    required this.hour,
    required this.top,
    required this.open,
    required this.stoneWidth,
    required this.ground,
    required this.name,
    required this.stone,
    required this.actions,
  });

  final SceneSpec scene;
  final double hour, top, open, stoneWidth;
  final Color ground;
  final String name;
  final Widget stone;
  final List<Widget> actions;

  static const _bar = 62.0;

  /// Width of the stone once it stands in the bar.
  static const _small = 31.0;

  @override
  double get maxExtent => open + top;

  @override
  double get minExtent => _bar + top;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final t = clamp01(shrink / (maxExtent - minExtent));
    final light = Light.at(hour, scene.air);
    final white = light.skyTop.computeLuminance() < .42;
    final height = math.max(minExtent, maxExtent - shrink);
    final tall = TurningStone.heightFor(stoneWidth);
    final width = MediaQuery.sizeOf(context).width;
    final scale = lerp(1, _small / stoneWidth, smoothstep(0, 1, t));
    // Foot and middle of the stone, on the ridge and then in the bar.
    final foot = lerp(height - 6, top + _bar - 7, smoothstep(.55, 1, t));
    final middle = lerp(width / 2, Space.gutter + _small / 2, smoothstep(.35, 1, t));
    return Material(
      type: MaterialType.transparency,
      child: MediaQuery.withNoTextScaling(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              top: -shrink * .40,
              left: 0,
              right: 0,
              height: maxExtent,
              child: TiltBuilder(
                builder: (_, tilt) => Diorama(scene: scene, hour: hour, shift: tilt),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: light.skyTop.withValues(alpha: clamp01(t * 1.15 - .15) * .92),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              height: RidgeEdge.height,
              child: RidgeEdge(color: ground, open: 1 - t, seed: scene.seed),
            ),
            Positioned(
              left: middle - stoneWidth / 2,
              top: foot - tall,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.bottomCenter,
                child: IgnorePointer(ignoring: t > .5, child: stone),
              ),
            ),
            Positioned(
              left: Space.gutter + _small + 13,
              right: Space.gutter + 118,
              top: top,
              height: _bar,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: smoothstep(.78, 1, t),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.heading.copyWith(
                          fontSize: 18,
                          color: white ? Colors.white : const Color(0xFF0E1D26),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: top + 8,
              right: Space.gutter,
              child: Row(children: actions),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_YouDelegate old) => true;
}
