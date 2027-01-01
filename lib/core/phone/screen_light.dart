import 'package:flutter/widgets.dart';

import 'phone.dart';

/// Keeps the screen on while [child] is showing, and sets it to [level] from 0
/// to 1 when given. For anything held out to somebody or read with full hands:
/// a pass under a scanner, a lantern, a headcount, an SOS.
///
/// Everything goes back to normal when it leaves, when another page covers it
/// and when the app goes to the background.
class ScreenLight extends StatefulWidget {
  const ScreenLight({required this.child, this.level, this.enabled = true, super.key});

  final Widget child;

  /// Null leaves the brightness as it is.
  final double? level;

  final bool enabled;

  @override
  State<ScreenLight> createState() => _ScreenLightState();
}

class _ScreenLightState extends State<ScreenLight> {
  /// Everyone who wants light right now. The last to ask sets the brightness.
  static final _lit = <_ScreenLightState>[];
  static bool _awake = false;
  static double? _level;

  late final AppLifecycleListener _life;
  bool _inFront = true;
  bool _onTop = true;

  @override
  void initState() {
    super.initState();
    final now = WidgetsBinding.instance.lifecycleState;
    _inFront = now == null || now == AppLifecycleState.resumed;
    _life = AppLifecycleListener(
      onStateChange: (state) {
        _inFront = state == AppLifecycleState.resumed;
        _update();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A tab or page behind another has its tickers stopped, a page that is
    // covered is no longer current.
    _onTop = TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);
    _update();
  }

  @override
  void didUpdateWidget(ScreenLight old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    _life.dispose();
    _lit.remove(this);
    _apply();
    super.dispose();
  }

  void _update() {
    _lit.remove(this);
    if (widget.enabled && _inFront && _onTop) _lit.add(this);
    _apply();
  }

  static void _apply() {
    final awake = _lit.isNotEmpty;
    final level = _lit.reversed.map((s) => s.widget.level).nonNulls.firstOrNull;
    if (awake != _awake) Phone.keepAwake(_awake = awake);
    if (level != _level) Phone.brightness(_level = level);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
