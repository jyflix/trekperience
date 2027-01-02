import 'dart:async';

import 'package:flutter/widgets.dart';

import 'second_tap.dart';

/// Takes no taps for a moment after [of] has changed, and with [fromTheStart]
/// also when it has only just appeared.
///
/// A finger comes down a quarter of a second after the eye has aimed it. What
/// has moved or come there in the meantime is not what was meant.
class HoldStill extends StatefulWidget {
  const HoldStill({
    required this.child,
    this.of,
    this.moment = const Duration(milliseconds: 400),
    this.fromTheStart = false,
    super.key,
  });

  final Object? of;
  final Duration moment;
  final bool fromTheStart;
  final Widget child;

  @override
  State<HoldStill> createState() => _HoldStillState();
}

class _HoldStillState extends State<HoldStill> {
  Timer? _wait;

  void _hold() {
    _wait?.cancel();
    _wait = Timer(widget.moment, () => setState(() => _wait = null));
  }

  @override
  void initState() {
    super.initState();
    if (widget.fromTheStart) _hold();
  }

  @override
  void didUpdateWidget(HoldStill old) {
    super.didUpdateWidget(old);
    if (old.of != widget.of) _hold();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SecondTap.asleep(isAsleep: _wait != null, child: widget.child);
}
