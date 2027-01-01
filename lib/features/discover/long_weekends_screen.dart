import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/holidays_data.dart';
import '../../data/store/long_weekends.dart';
import '../../domain/domain.dart';
import 'leave_ask.dart';
import 'long_weekend.dart';

/// Which public holidays join up with a weekend, and what can be walked in the
/// days they make. Every day of leave somebody is ready to give raises another
/// stone in the row.
class LongWeekendsScreen extends ConsumerStatefulWidget {
  const LongWeekendsScreen({super.key});

  @override
  ConsumerState<LongWeekendsScreen> createState() => _LongWeekendsScreenState();
}

/// A long weekend on the page. It stays the same one while its days change.
class _Stretch {
  _Stretch(this.free);

  Break free;

  /// Its stones rise once, when it first comes into sight.
  bool seen = false;
}

class _LongWeekendsScreenState extends ConsumerState<LongWeekendsScreen> {
  final _list = GlobalKey<SliverAnimatedListState>();
  int _leave = 1;
  late final List<_Stretch> _shown = [
    for (final free in ref.read(longWeekendsProvider(_leave))) _Stretch(free),
  ];

  void _giveLeave(int days) {
    setState(() => _leave = days);
    _change(ref.read(longWeekendsProvider(days)));
  }

  /// Lets what is over go, makes room for what is new, and lets the rest grow
  /// or shrink where it stands.
  void _change(List<Break> next) {
    final list = _list.currentState!;
    final pace = Motion.reduced(context) ? Duration.zero : Motion.settle;
    final now = <_Stretch?>[];
    for (final free in next) {
      now.add(_shown.where((old) => !now.contains(old) && old.free.meets(free)).firstOrNull);
    }
    for (var i = _shown.length - 1; i >= 0; i--) {
      if (now.contains(_shown[i])) continue;
      final gone = _shown.removeAt(i);
      list.removeItem(
        i,
        (context, size) => IgnorePointer(child: _item(gone, size)),
        duration: pace,
      );
    }
    setState(() {
      for (final (i, free) in next.indexed) {
        if (now[i] case final same?) {
          same.free = free;
        } else {
          _shown.insert(i, _Stretch(free));
          list.insertItem(i, duration: pace);
        }
      }
    });
  }

  Widget _item(_Stretch stretch, Animation<double> size) => SizeTransition(
    key: ObjectKey(stretch),
    sizeFactor: CurvedAnimation(parent: size, curve: Motion.cross),
    alignment: Alignment.topCenter,
    child: FadeTransition(
      opacity: size,
      child: LongWeekend(
        free: stretch.free,
        fromGround: !stretch.seen,
        onSeen: () => stretch.seen = true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(longWeekendsProvider(_leave), (_, next) => _change(next));
    final free = ref.watch(longWeekendsProvider(_leave));
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const TrailBar(title: 'Long weekends'),
          SliverToBoxAdapter(
            child: Padding(
              padding: Space.pageOf(context).copyWith(top: 4, bottom: 30),
              child: LeaveAsk(free: free, leave: _leave, onLeave: _giveLeave),
            ),
          ),
          SliverAnimatedList(
            key: _list,
            initialItemCount: _shown.length,
            findChildIndexCallback: (key) {
              final at = _shown.indexOf((key as ObjectKey).value! as _Stretch);
              return at < 0 ? null : at;
            },
            itemBuilder: (context, i, size) => _item(_shown[i], size),
          ),
          if (free.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: Space.pageOf(context),
                child: const EmptyState(
                  title: 'None without leave',
                  message: 'Give a day of leave and see which days join up.',
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: Space.pageOf(context)
                  .copyWith(bottom: 32 + MediaQuery.paddingOf(context).bottom),
              child: const _AboutTheDates(),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutTheDates extends StatelessWidget {
  const _AboutTheDates();

  @override
  Widget build(BuildContext context) {
    final style = Type.small.soft(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('About these dates'),
        Text(
          'They come from the central government’s list for $lastFullYear, as several sites print '
          'it, and were checked on ${Format.date(DateTime.parse(holidaysCheckedOn))}. States, banks '
          'and companies keep their own lists, so look at yours before you book.',
          style: style,
        ),
        const SizedBox(height: 10),
        Text(
          'For ${lastFullYear + 1} there are only the holidays that never move. The full list '
          'comes out in the summer before.',
          style: style,
        ),
        const SizedBox(height: 10),
        Text(
          'The days of a trek are the days in its plan. Getting to the start and home again comes '
          'on top.',
          style: style,
        ),
      ],
    );
  }
}
