import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/trek_picker.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'compare_choices.dart';
import 'compare_facts.dart' show Side;
import 'compare_header.dart';
import 'compare_parts.dart';
import 'trek_status.dart';

/// Two treks and one honest answer.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({this.a, this.b, super.key});

  final String? a;
  final String? b;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> with SingleTickerProviderStateMixin {
  /// How far the ridge still has to swing, in half turns.
  late final _turn = AnimationController.unbounded(vsync: this);
  final _scroll = ScrollController();
  late String? _a = widget.a;
  late String? _b = widget.b == widget.a ? null : widget.b;

  @override
  void dispose() {
    _turn.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _put(Side side, Trek trek) {
    final full = (side == Side.a ? _b : _a) != null;
    Haptics.land();
    setState(() => side == Side.a ? _a = trek.id : _b = trek.id);
    // The answer is at the top.
    if (full && _scroll.hasClients && _scroll.offset > 0) {
      Motion.reduced(context)
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Motion.settle, curve: Motion.cross).ignore();
    }
  }

  Future<void> _choose(Side side) async {
    final now = side == Side.a ? _a : _b, other = side == Side.a ? _b : _a;
    final trek = await pickTrek(
      context,
      title: now == null ? 'Choose a trek' : 'Put another in its place',
      where: (trek) => trek.id != other && trek.id != now,
    );
    if (trek != null && mounted) _put(side, trek);
  }

  void _swap() {
    Haptics.tick();
    final a = _a;
    setState(() {
      _a = _b;
      _b = a;
    });
    if (Motion.reduced(context)) return;
    // With the names changed round, half a turn back is where things stand.
    _turn.value -= 1;
    _turn
        .animateTo(0, duration: const Duration(milliseconds: 1100), curve: Motion.cross)
        .whenComplete(Haptics.land)
        .ignore();
  }

  @override
  Widget build(BuildContext context) {
    final treks = ref.watch(liveTreksProvider);
    Trek? find(String? id) => treks.where((trek) => trek.id == id).firstOrNull;
    final a = find(_a), b = find(_b);
    final month = ref.watch(todayProvider).month;
    final me = ref.watch(currentUserProvider);
    final saved = ref.watch(savedTreksProvider);
    return Scaffold(
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          CompareHeader(a: a, b: b, turn: _turn, onChoose: _choose, onSwap: _swap),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              Space.gutter,
              0,
              Space.gutter,
              MediaQuery.paddingOf(context).bottom + 36,
            ),
            sliver: SliverToBoxAdapter(
              child: a != null && b != null
                  ? Comparison(
                      a: a,
                      b: b,
                      month: month,
                      me: me != null && me.toldFitness ? me : null,
                    )
                  : CompareChoices(
                      key: ValueKey(a?.id ?? b?.id),
                      beside: a ?? b,
                      saved: [
                        for (final trek in treks)
                          if (saved.contains(trek.id)) trek,
                      ],
                      treks: treks,
                      month: month,
                      onPick: (trek) => _put(a == null ? Side.a : Side.b, trek),
                      onBrowse: () => _choose(a == null ? Side.a : Side.b),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
