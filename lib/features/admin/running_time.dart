import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../data/store/clock.dart';

/// Time that has passed, as it ticks: "26:14" within the hour, then
/// "3 h 12 min", then "2 days".
String runningTime(Duration since) {
  if (since.isNegative) return '00:00';
  if (since.inHours < 1) return Format.clock(since).substring(3);
  if (since.inDays < 1) return Format.duration(since);
  return Format.days(since.inDays);
}

/// The same for a screen reader, which should not count seconds.
String spokenTime(Duration since) => since.inDays < 1 ? Format.duration(since) : runningTime(since);

/// Shows how long something has been going on, and keeps counting.
///
/// Stands still while its tab is out of sight, and catches up when it comes
/// back.
class Since extends ConsumerStatefulWidget {
  const Since(this.at, {required this.style, this.before = '', this.after = '', super.key});

  final DateTime at;
  final TextStyle style;

  /// Words around the time.
  final String before;
  final String after;

  @override
  ConsumerState<Since> createState() => _SinceState();
}

class _SinceState extends ConsumerState<Since> {
  Timer? _tick;
  late Duration _passed = _now();

  Duration _now() => ref.read(clockProvider)().difference(widget.at);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tick?.cancel();
    _tick = null;
    if (!TickerMode.valuesOf(context).enabled) return;
    _passed = _now();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final next = _now();
      if (runningTime(next) != runningTime(_passed)) setState(() => _passed = next);
    });
  }

  @override
  void didUpdateWidget(Since old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) _passed = _now();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    '${widget.before}${runningTime(_passed)}${widget.after}',
    semanticsLabel: '${widget.before}${spokenTime(_passed)}${widget.after}',
    style: widget.style,
  );
}

/// [Since] for a large figure beside other words: it gets smaller rather than
/// wider than [share] of the screen. "23 h 59 min" is a lot longer than
/// "26:14".
class SinceWithin extends StatelessWidget {
  const SinceWithin(this.share, this.at, {required this.style, super.key});

  final double share;
  final DateTime at;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * share),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Since(at, style: style),
    ),
  );
}
