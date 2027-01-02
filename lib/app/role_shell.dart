import 'dart:math' as math;

import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../common/account_switcher.dart';
import '../core/motion/motion.dart';
import '../core/scenery/noise.dart' show clamp01;
import '../data/store/approvals.dart';
import '../data/store/incidents.dart';
import '../data/store/notices.dart';
import '../data/store/users.dart';
import '../domain/models/incident.dart';
import 'live_strip.dart';
import 'ridge_bar.dart';
import 'routes.dart';
import 'tabs.dart';

/// What is waiting behind each tab, by its path. Tabs a role does not have are
/// simply not shown, so nothing here asks who is looking.
final tabBadgesProvider = Provider<Map<String, int>>((ref) {
  final open = ref
      .watch(visibleIncidentsProvider)
      .where((incident) => incident.status != IncidentStatus.resolved)
      .length;
  return {
    Routes.you: ref.watch(unreadCountProvider),
    Routes.incidents: open,
    Routes.safety: open,
    Routes.approvals: ref.watch(pendingApprovalsProvider).length,
  };
});

/// Holds the five tabs of whoever is signed in.
class RoleShell extends ConsumerWidget {
  const RoleShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  void _open(TabSpec tab) {
    final branch = Tabs.all.indexOf(tab);
    // Tapping the tab you are on takes you back to its start.
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = Tabs.of(ref.watch(roleProvider));
    final at = tabs.indexOf(Tabs.all[shell.currentIndex]).clamp(0, tabs.length - 1);
    return PopScope(
      canPop: at == 0,
      onPopInvokedWithResult: (left, _) {
        if (!left) _open(tabs.first);
      },
      child: Scaffold(
        extendBody: true,
        body: _InOnePlace(shell),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiveStrip(hidden: tabs[at] == Tabs.trail),
            RidgeBar(
              tabs: tabs,
              index: at,
              badges: ref.watch(tabBadgesProvider),
              onTap: (i) => _open(tabs[i]),
              onHold: (i) {
                if (tabs[i] == Tabs.you) showAccountSwitcher(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The tabs can only be in one place. Somebody who is back home at once comes to
/// a new page while the one they left from is still leaving, and that one has to
/// let go of them first.
class _InOnePlace extends StatefulWidget {
  const _InOnePlace(this.shell);

  final StatefulNavigationShell shell;

  @override
  State<_InOnePlace> createState() => _InOnePlaceState();
}

class _InOnePlaceState extends State<_InOnePlace> {
  /// Who has them now, by the key they have in every place.
  static final _places = <Key, _InOnePlaceState>{};

  late final Key _key = widget.shell.key!;
  bool _isHere = true;

  @override
  void initState() {
    super.initState();
    final before = _places[_key];
    _places[_key] = this;
    if (before != null) {
      _isHere = false;
      _takeFrom(before);
    }
  }

  /// Takes two frames, in which the new page is too faint to be seen.
  Future<void> _takeFrom(_InOnePlaceState before) async {
    await WidgetsBinding.instance.endOfFrame;
    before._show(false);
    await WidgetsBinding.instance.endOfFrame;
    _show(_places[_key] == this);
  }

  void _show(bool here) {
    if (mounted) setState(() => _isHere = here);
  }

  @override
  void dispose() {
    if (_places[_key] == this) _places.remove(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _isHere ? widget.shell : const SizedBox.expand();
}

/// Keeps every visited tab alive and clears from one to the next.
class TabStage extends StatefulWidget {
  const TabStage({required this.index, required this.children, super.key});

  final int index;
  final List<Widget> children;

  @override
  State<TabStage> createState() => _TabStageState();
}

class _TabStageState extends State<TabStage> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );
  int? _from;

  /// How much of the leaving and of the arriving tab could be seen when the
  /// change began. More than nothing when it cuts another one short.
  double _left = 1, _arrived = 0;

  /// The fingers on the tabs. They are taken off when a tab is left, as a page
  /// does that closes: whoever goes back with the other hand has not pressed
  /// what they still hold.
  final _fingers = <int>{};

  @override
  void didUpdateWidget(TabStage old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _fingers.toList().forEach(GestureBinding.instance.cancelPointer);
    if (Motion.reduced(context)) {
      _c.value = 1;
      return;
    }
    final arrived = widget.index == _from && _c.isAnimating ? _leaving : 0.0;
    _left = _arriving;
    _arrived = arrived;
    _from = old.index;
    _c.forward(from: 0);
  }

  double get _arriving => math.max(_arrived, clamp01((_c.value - .18) / .55));
  double get _leaving => _left * clamp01(1 - _c.value / .3);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Listener(
      onPointerDown: (finger) => _fingers.add(finger.pointer),
      onPointerUp: (finger) => _fingers.remove(finger.pointer),
      onPointerCancel: (finger) => _fingers.remove(finger.pointer),
      child: Stack(
        fit: StackFit.expand,
        children: [for (final (i, child) in widget.children.indexed) _layer(i, child)],
      ),
    ),
  );

  Widget _layer(int i, Widget child) {
    final here = i == widget.index;
    final leaving = i == _from && _c.isAnimating;
    return Offstage(
      offstage: !here && !leaving,
      child: TickerMode(
        enabled: here,
        child: HeroMode(
          // Two tabs can show the same trek; only the visible one may fly.
          enabled: here,
          child: IgnorePointer(
            ignoring: !here,
            child: Opacity(
              opacity: here ? _arriving : _leaving,
              child: Transform.translate(
                offset: Offset(0, here ? 14 * (1 - Motion.ascend.transform(_c.value)) : 0),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
