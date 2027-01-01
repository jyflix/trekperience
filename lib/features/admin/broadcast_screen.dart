import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/notices.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'dak_road.dart';
import 'home_window.dart';
import 'role_words.dart';
import 'sides.dart';
import 'showing_now.dart';
import 'starting_points.dart';

/// Writes to everyone, or to the people with a certain cap, and takes back
/// what no longer holds.
class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen>
    with SingleTickerProviderStateMixin {
  final _title = TextEditingController(), _body = TextEditingController();
  final _road = GlobalKey();
  final _scroll = ScrollController();
  late final _run = AnimationController(vsync: this);

  bool _showing = false;
  bool _sending = false;
  Set<Role> _audience = const {};
  AdvisoryLevel _level = AdvisoryLevel.info;

  @override
  void initState() {
    super.initState();
    for (final text in [_title, _body]) {
      text.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _run.dispose();
    _scroll.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _start(AdvisoryLevel level, String title, String body) => setState(() {
    _level = level;
    _title.text = title;
    _body.text = body;
  });

  /// The two sides are of different length, so each starts at the top.
  void _turnTo({required bool showing}) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _showing = showing);
  }

  void _useAgain(Announcement old) {
    _audience = old.audience;
    _start(old.level, old.title, old.body);
    _turnTo(showing: false);
  }

  Future<void> _send(String people) async {
    final sent = attempt(
      context,
      () => ref
          .read(announcementsProvider.notifier)
          .publish(level: _level, title: _title.text, body: _body.text, audience: _audience),
    );
    if (sent == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final still = Motion.reduced(context);
    // The road may be far above the button.
    if (_road.currentContext case final road?) {
      await Scrollable.ensureVisible(
        road,
        alignment: .28,
        duration: still ? Duration.zero : Motion.settle,
        curve: Motion.cross,
      );
    }
    if (!mounted) return;
    if (still) {
      _run.value = 1;
      await Future<void>.delayed(dakRunStill);
    } else {
      _run.duration = dakRun;
      await _run.forward().orCancel.catchError((Object _) {}, test: (e) => e is TickerCanceled);
    }
    if (!mounted) return;
    Haptics.land();
    _title.clear();
    _body.clear();
    _run.value = 0;
    setState(() {
      _sending = false;
      _audience = const {};
      _level = AdvisoryLevel.info;
    });
    _turnTo(showing: true);
    showToast(context, 'Sent to $people.', icon: Icons.check_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final counts = <Role, int>{};
    for (final user in ref.watch(usersProvider)) {
      counts.update(user.role, (n) => n + 1, ifAbsent: () => 1);
    }
    final reached = counts.entries
        .where((entry) => _audience.isEmpty || _audience.contains(entry.key))
        .fold(0, (sum, entry) => sum + entry.value);
    final people = Format.plural(reached, 'person', 'people');
    final up = ref.watch(announcementsProvider).where((item) => item.active).length;
    // Everyone's home starts alike, and most people are members.
    final reader = _audience.isEmpty ? Role.member : Role.values.firstWhere(_audience.contains);
    final title = _title.text.trim(), body = _body.text.trim();

    return TrailPage(
      title: 'Tell everyone',
      lede: 'A banner at the top of people’s home, and a notice that stays.',
      controller: _scroll,
      bottom: _showing
          ? null
          : SunButton(
              label: 'Send to $people',
              busy: _sending,
              onPressed: title.isEmpty || body.isEmpty ? null : () => _send(people),
            ),
      children: [
        IgnorePointer(
          ignoring: _sending,
          child: Sides(
            options: {false: 'Write', true: up == 0 ? 'Showing' : 'Showing, $up'},
            value: _showing,
            onChanged: (showing) => _turnTo(showing: showing),
          ),
        ),
        SizedBox(height: _showing ? 20 : 12),
        if (_showing)
          ShowingNow(onUseAgain: _useAgain, onWrite: () => _turnTo(showing: false))
        else
          // One piece, so that the road is still there when the page is at its
          // end.
          IgnorePointer(
            ignoring: _sending,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'To ${audienceWords(_audience)}',
                          style: Type.title.ink(context),
                        ),
                      ),
                      if (_audience.isNotEmpty)
                        QuietButton(
                          label: 'Everyone',
                          onPressed: () => setState(() => _audience = const {}),
                        ),
                    ],
                  ),
                ),
                DakRoad(
                  key: _road,
                  audience: _audience,
                  counts: counts,
                  run: _run,
                  onRole: (role) {
                    Haptics.tick();
                    setState(() => _audience = audienceAfter(_audience, role));
                  },
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final level in AdvisoryLevel.values)
                      PickChip(
                        label: level.label,
                        // The ones on the banner.
                        icon: switch (level) {
                          AdvisoryLevel.info => Icons.campaign_outlined,
                          AdvisoryLevel.advisory => Icons.warning_amber_rounded,
                          AdvisoryLevel.alert => Icons.report_outlined,
                        },
                        picked: level == _level,
                        onTap: () => setState(() => _level = level),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(switch (_level) {
                  AdvisoryLevel.info => 'Good to know. People see the title and tap for the rest.',
                  AdvisoryLevel.advisory =>
                    'Something to plan around. People see the title and tap for the rest.',
                  AdvisoryLevel.alert => 'Danger now. It comes first and is open from the start.',
                }, style: Type.small.soft(context)),
                const SizedBox(height: 20),
                Entry(
                  label: 'Title',
                  controller: _title,
                  hint: 'What it is about, in a few words',
                  maxLength: 60,
                  action: TextInputAction.next,
                ),
                const SizedBox(height: 10),
                Entry(
                  label: 'Message',
                  controller: _body,
                  hint: 'What is going on, and what to do',
                  lines: 3,
                  maxLength: 360,
                ),
                if (title.isEmpty && body.isEmpty)
                  _StartingPoints(onPick: (point) => _start(point.level, point.title, point.body))
                else ...[
                  SectionTitle(
                    'On ${reader.withArticle}’s home',
                    padding: const EdgeInsets.only(top: 12, bottom: 12),
                  ),
                  HomeWindow(
                    role: reader,
                    announcement: Announcement(
                      id: 'draft',
                      level: _level,
                      title: title.isEmpty ? 'It needs a title' : title,
                      body: body.isEmpty ? 'And a message.' : body,
                      audience: _audience,
                      at: ref.watch(clockProvider)(),
                      byName: ref.watch(currentUserProvider)?.name ?? '',
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _StartingPoints extends ConsumerWidget {
  const _StartingPoints({required this.onPick});

  final ValueChanged<StartingPoint> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Start from, in ${Format.month(today.month)}',
          padding: const EdgeInsets.only(top: 12, bottom: 12),
        ),
        RowGroup(
          children: [
            for (final point in startingPoints(today.month))
              TrailRow(
                title: point.title,
                detail: point.body.split('. ').first.replaceFirst(RegExp(r'\.?$'), '.'),
                trailing: const Icon(Icons.north_west_rounded, size: 20),
                onTap: () => onPick(point),
              ),
          ],
        ),
      ],
    );
  }
}
