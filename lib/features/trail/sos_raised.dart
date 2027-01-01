import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/ui/stone_road.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../domain/domain.dart';
import 'sos_contacts.dart';
import 'sos_flare.dart';
import 'sos_ready.dart';
import 'sos_wait.dart';
import 'sos_words.dart';

/// After the button: what to do next and what the app did not do, whom to tell
/// and in which words, and at the end what has been answered in the app.
class SosRaised extends ConsumerWidget {
  const SosRaised({
    required this.call,
    required this.at,
    required this.isFresh,
    required this.position,
    required this.onReason,
    required this.onAgain,
    super.key,
  });

  final Incident call;
  final Whereabouts at;

  /// Raised a moment ago on this page, so the flare still has to go up.
  final bool isFresh;

  /// The button that looks for a position, with whatever it has to say.
  final Widget position;
  final ValueChanged<IncidentKind> onReason;

  /// Starts over after this call was closed.
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final hour = now.hour + now.minute / 60;
    final scene = at.trek?.scene ?? EmptyState.quiet;
    final replies = repliesTo(call);
    final screen = MediaQuery.sizeOf(context);
    final textScale = math.min(1.25, MediaQuery.textScalerOf(context).scale(10) / 10);
    // On a narrow phone with large text the button would eat the headline.
    final hasRoom = screen.width / textScale >= 300;
    final safe = _SafeButton(onTap: () => _askSafe(context, ref), onScene: hasRoom);
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SceneHeader(
                  scene: scene,
                  hour: hour,
                  height: 250,
                  title: sosHeadline(call),
                  detail: sosDetail(call),
                  actions: [
                    if (call.isOpen && hasRoom) ...[
                      // The header keeps clear the room of one round button
                      // for every action, and this one is wider than that.
                      const SizedBox.shrink(),
                      if (textScale > 1.1) const SizedBox.shrink(),
                      safe,
                    ],
                  ],
                  wrapScene: (scene) =>
                      FlareSky(status: call.status, launch: isFresh, child: scene),
                ),
                SliverPadding(
                  padding: Space.pageOf(context),
                  sliver: SliverList.list(
                    children: Ascend.all([
                      const SizedBox(height: 6),
                      if (call.isOpen) _Truth(call),
                      if (replies.isNotEmpty) _Replies(replies),
                      if (call.isOpen && !hasRoom)
                        Padding(padding: const EdgeInsets.only(top: 20), child: safe),
                      ...call.isOpen ? _open(context) : _closed(context, ref),
                      const SizedBox(height: 32),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          if (call.isOpen) const BottomDock(child: Call112()),
        ],
      ),
    );
  }

  List<Widget> _open(BuildContext context) {
    return [
      const SizedBox(height: 18),
      MessageContact(call: call, at: at),
      const SizedBox(height: 10),
      TellThem(call: call, at: at, position: position),
      if (reasonOf(call) == null) ...[
        const SizedBox(height: 26),
        WhatHappened(
          picked: null,
          onPicked: (kind) {
            if (kind != null) onReason(kind);
          },
        ),
      ],
      StateHelplines(at.trek),
      const WhileYouWait(),
      const SectionTitle('Your SOS in the app'),
      _Road(call),
    ];
  }

  List<Widget> _closed(BuildContext context, WidgetRef ref) {
    final closed = reachedAt(call, IncidentStatus.resolved);
    final when = closed == null ? '' : ' at ${Format.time(closed)}';
    final leader = ref.watch(myLeaderProvider);
    final told = leader == null ? 'The admin was' : '${leader.firstName} and the admin were';
    // The app cannot call anybody back. Only they know whom they have reached.
    final others = call.isDrill
        ? ''
        : ' If you called 112 or sent your message, tell them too, so that nobody goes on '
              'looking for you.';
    return [
      const SizedBox(height: 22),
      Text(
        isSafeByOwnWord(call)
            ? '$told told in the app$when that you are safe.$others'
            : '${call.events.last.byName} closed it in the app$when.$others',
        style: Type.body.ink(context),
      ),
      const SizedBox(height: 22),
      SunButton(label: 'Done', onPressed: () => _leave(context)),
      const SizedBox(height: 10),
      QuietButton(label: 'Call for help again', expand: true, onPressed: onAgain),
      const SectionTitle('Your SOS in the app'),
      _Road(call),
    ];
  }

  void _leave(BuildContext context) => context.canPop() ? context.pop() : context.go(Routes.home);

  Future<void> _askSafe(BuildContext context, WidgetRef ref) async {
    final sure = await showTrailSheet<bool>(
      context,
      title: 'Are you safe now?',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This closes your SOS in the app. If you have called 112, call them again and say '
            'that you are safe.',
            style: Type.body.soft(context),
          ),
          const SizedBox(height: 20),
          SunButton(label: 'Yes, I am safe', onPressed: () => Navigator.of(context).pop(true)),
          const SizedBox(height: 10),
          QuietButton(
            label: 'Not yet',
            expand: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    attemptDo(context, () => ref.read(incidentsProvider.notifier).markSafe(call.id));
  }
}

/// Ends the call. In the sky it stays in sight on the whole page, out of the way
/// of a thumb that is after 112.
class _SafeButton extends StatelessWidget {
  const _SafeButton({required this.onTap, required this.onScene});

  final VoidCallback onTap;
  final bool onScene;

  @override
  Widget build(BuildContext context) {
    if (!onScene) {
      return QuietButton(
        label: 'I am safe',
        icon: Icons.check_rounded,
        expand: true,
        onPressed: onTap,
      );
    }
    return Pressable(
      onTap: onTap,
      depth: .05,
      label: 'I am safe',
      focusRadius: BorderRadius.circular(23),
      child: Container(
        height: 46,
        padding: const EdgeInsets.fromLTRB(13, 0, 17, 0),
        decoration: BoxDecoration(
          color: const Color(0x8C101B24),
          borderRadius: BorderRadius.circular(23),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_rounded, size: 21, color: Colors.white),
            const SizedBox(width: 7),
            Text('I am safe', style: Type.label.copyWith(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

/// How far the call has come, as stones along a road.
class _Road extends StatelessWidget {
  const _Road(this.call);

  final Incident call;

  static const _icons = {
    IncidentStatus.raised: Icons.campaign_rounded,
    IncidentStatus.acknowledged: Icons.visibility_rounded,
    IncidentStatus.responding: Icons.chat_bubble_rounded,
    IncidentStatus.resolved: Icons.flag_rounded,
  };

  /// Not "Help on the way", which is what a leader calls it: nobody comes
  /// because of the app.
  static const _labels = {
    IncidentStatus.raised: 'Noted',
    IncidentStatus.acknowledged: 'Seen',
    IncidentStatus.responding: 'Answered',
    IncidentStatus.resolved: 'Closed',
  };

  bool _isPast(IncidentStatus status) => status.index < call.status.index;

  @override
  Widget build(BuildContext context) => StoneRoad(
    stops: [
      for (final status in IncidentStatus.values)
        RoadStop(
          _labels[status]!,
          icon: _icons[status],
          // An answer is also proof that somebody saw it. A call that was closed
          // before anybody did was never answered, and the road says so.
          done: reachedAt(call, status) != null || (call.isOpen && _isPast(status)),
          skipped: !call.isOpen && _isPast(status) && reachedAt(call, status) == null,
          detail: switch (reachedAt(call, status)) {
            final at? => Format.time(at),
            null => null,
          },
        ),
    ],
  );
}

/// What the leader and the desk have written, in their words.
class _Replies extends StatelessWidget {
  const _Replies(this.replies);

  final List<IncidentEvent> replies;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Panel(
      color: context.palette.sunWash,
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, reply) in replies.take(4).indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              Text(reply.text, style: (i == 0 ? Type.heading : Type.body).ink(context)),
              const SizedBox(height: 2),
              Text(
                '${reply.byName}, ${reply.byRole.label.toLowerCase()}, ${Format.time(reply.at)}',
                style: Type.small.soft(context),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The app's own part in this, before anything else on the page.
class _Truth extends ConsumerWidget {
  const _Truth(this.call);

  final Incident call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (bold, rest) = sosTruth(call, ref.watch(myLeaderProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(bold, style: Type.heading.ink(context)),
        const SizedBox(height: 3),
        Text(rest, style: Type.body.soft(context)),
      ],
    );
  }
}
