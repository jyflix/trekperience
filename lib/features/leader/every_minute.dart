import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/store/clock.dart';

/// Builds again as the minutes pass, for screens that go by the hour: where the
/// group should be, what is due, how long ago somebody was counted.
///
/// Stands still while its tab is out of sight, and catches up when it is back.
class EveryMinute extends ConsumerStatefulWidget {
  const EveryMinute({required this.builder, super.key});

  final Widget Function(BuildContext context, WidgetRef ref, DateTime now) builder;

  @override
  ConsumerState<EveryMinute> createState() => _EveryMinuteState();
}

class _EveryMinuteState extends ConsumerState<EveryMinute> {
  Timer? _tick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tick?.cancel();
    _tick = TickerMode.valuesOf(context).enabled
        ? Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}))
        : null;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, ref, ref.watch(clockProvider)());
}
