import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/clock.dart';
import '../../data/store/prepare.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'flight_painter.dart';
import 'gear_glyph.dart';
import 'gear_look.dart';
import 'packing_header.dart';
import 'packing_own.dart';
import 'packing_plan.dart';
import 'packing_rows.dart';
import 'packing_weight.dart';
import 'rucksack_layout.dart';
import 'rucksack_motion.dart';
import 'tick_mark.dart';

/// Packing for one trek, with the rucksack itself as the interface: what you
/// tick flies into it and lies where it should be packed.
class PackingScreen extends ConsumerWidget {
  const PackingScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trek = ref.watch(trekByIdProvider(trekId));
    if (trek == null) {
      return TrailPage(
        title: 'Packing',
        children: [
          EmptyState(
            title: 'This trek is gone',
            message: 'It is no longer in the catalogue. Pick another one to pack for.',
            action: 'See all treks',
            onAction: () => context.go(Routes.explore),
          ),
        ],
      );
    }
    return _Packing(trek);
  }
}

class _Packing extends ConsumerStatefulWidget {
  const _Packing(this.trek);

  final Trek trek;

  @override
  ConsumerState<_Packing> createState() => _PackingState();
}

class _PackingState extends ConsumerState<_Packing> with SingleTickerProviderStateMixin {
  late final _motion = RucksackMotion(this);
  final _bag = GlobalKey();
  final _sky = GlobalKey();
  bool _onlyLeft = false;

  /// Categories shown as a single line. What was finished before today starts
  /// out folded, so that the next job is at the top. Nothing folds by itself
  /// after that: the list must not jump under anyone's thumb.
  late final _folded = {
    for (final (category, items) in ref.read(packPlanProvider(_trekId)).sections)
      if (category != null && items.every(ref.read(packPlanProvider(_trekId)).isIn)) category,
  };

  /// Worked out again only when the list itself changes.
  BagLayout? _layout;
  Object? _layoutOf;

  String get _trekId => widget.trek.id;
  PackingNotifier get _packing => ref.read(packingProvider(_trekId).notifier);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.still = Motion.reduced(context);
    _show(ref.read(packPlanProvider(_trekId)));
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _show(PackPlan plan) {
    final list = [for (final item in plan.items) item.id].join(' ');
    if (_layoutOf != list) {
      _layoutOf = list;
      _layout = BagLayout([for (final item in plan.items) (item.id, plan.lookOf(item))]);
    }
    final ids = {for (final item in plan.packed) item.id};
    final (:slots, :fullness) = _layout!.pack(ids);
    _motion.show(
      looks: {for (final item in plan.items) item.id: (plan.lookOf(item), item.grams ?? 200)},
      slots: slots,
      full: fullness,
      ready: plan.ready,
    );
  }

  // ------------------------------------------------------------------ places

  RenderBox? _boxOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  /// From the screen to the layer that things fly in.
  Rect? _toSky(Rect onScreen) {
    final sky = _boxOf(_sky);
    return sky == null ? null : sky.globalToLocal(onScreen.topLeft) & onScreen.size;
  }

  /// Where a flying thing meets the bag: above its mouth, or right at its place
  /// when it goes on the outside.
  Rect? _landing(BagFlight flight) {
    if (flight.home case final home?) return home;
    final sky = _boxOf(_sky), bag = _boxOf(_bag);
    if (sky == null || bag == null) return null;
    final look = flight.look;
    final (unit, size) = switch (look.place) {
      GearPlace.inside => (const Offset(0, BagBox.mouthY - 30), look.size * (_layout?.scale ?? 1)),
      GearPlace.bag => (BagBox.window.center, const Size(96, 110)),
      _ => (_motion.slotOf(flight.id)?.center ?? BagBox.window.center, look.size),
    };
    final s = BagBox.scaleIn(bag.size);
    final at = sky.globalToLocal(
      bag.localToGlobal(BagBox.toBox(unit.translate(0, _motion.drop), bag.size)),
    );
    return Rect.fromCenter(center: at, width: size.width * s, height: size.height * s);
  }

  // ------------------------------------------------------------------ actions

  void _toggle(PackPlan plan, PackItem item, Rect glyph) {
    if (!plan.isIn(item)) {
      final look = plan.lookOf(item);
      final from = _toSky(GearGlyphFrame.of(look, glyph));
      if (from != null) _motion.launch(item.id, look, from);
    }
    _packing.toggle(item.id);
  }

  void _empty(PackPlan plan) {
    final were = [for (final item in plan.packed) item.id];
    _packing.reset();
    showToast(
      context,
      'The bag is empty again.',
      action: 'Undo',
      onAction: () {
        if (!mounted) return;
        final now = ref.read(packingProvider(_trekId)).packed;
        for (final id in were) {
          if (!now.contains(id)) _packing.toggle(id);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(packPlanProvider(_trekId));
    ref.listen(packPlanProvider(_trekId), (_, plan) => _show(plan));
    final trek = widget.trek;
    final today = ref.watch(todayProvider);
    final trip = ref.watch(
      myTripsProvider.select(
        (trips) => trips.where((t) => t.trek.id == trek.id && t.isAhead(today)).firstOrNull,
      ),
    );
    final rented = trip?.booking.extras.gearIds ?? const <String>{};
    final month = trip?.batch.start.month ?? today.month;

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              PackingHeader(
                trek: trek,
                plan: plan,
                motion: _motion,
                bagKey: _bag,
                onDropped: (item, at) => _toggle(
                  plan,
                  item,
                  Rect.fromCenter(center: at - const Offset(0, 40), width: 72, height: 72),
                ),
              ),
              SliverPadding(
                padding: Space.page.copyWith(
                  top: 14,
                  bottom: 40 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverList.list(
                  children: Ascend.all([
                    if (trek.region.isHimalayan) ...[WeightLine(plan), const SizedBox(height: 22)],
                    _Intro(trek: trek, month: month, booked: trip != null),
                    const SizedBox(height: 16),
                    Segments<bool>(
                      options: {
                        false: 'All ${plan.items.length}',
                        true: 'To pack ${plan.left.length}',
                      },
                      value: _onlyLeft,
                      onChanged: (v) => setState(() => _onlyLeft = v),
                    ),
                    Fold(
                      open: _onlyLeft && plan.left.isEmpty,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 28),
                        child: Text(
                          'Everything on the list is in the bag.',
                          style: Type.body.soft(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final (category, items) in plan.sections)
                      if (category != null) _section(plan, category, items, rented),
                    OwnThings(
                      items: [
                        for (final item in plan.items)
                          if (item.isOwn) item,
                      ],
                      row: (item, remove) => _row(plan, item, rented, remove: remove),
                      isShown: (item) => !_onlyLeft || !plan.isIn(item),
                      trekId: _trekId,
                    ),
                    const SizedBox(height: 26),
                    TrailRow(
                      icon: Icons.menu_book_rounded,
                      title: 'How to load it',
                      detail: 'What goes where, and how to fit the straps. A 3 minute lesson.',
                      onTap: () => context.push(Routes.lesson('packing-a-rucksack')),
                    ),
                    if (plan.packed.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: QuietButton(
                          icon: Icons.restart_alt_rounded,
                          label: 'Empty the bag',
                          onPressed: () => _empty(plan),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: _sky,
                painter: FlightPainter(_motion, landing: _landing),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(PackPlan plan, GearCategory category, List<PackItem> items, Set<String> rented) {
    final inBag = items.where(plan.isIn).length;
    final folded = _folded.contains(category);
    return Fold(
      open: !_onlyLeft || inBag < items.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PackSectionTitle(
            category.label,
            done: inBag,
            of: items.length,
            folded: folded,
            onFold: () => setState(() => folded ? _folded.remove(category) : _folded.add(category)),
          ),
          Fold(
            open: !folded,
            child: Column(
              children: [
                for (final item in items)
                  Fold(
                    key: ValueKey(item.id),
                    open: !_onlyLeft || !plan.isIn(item),
                    child: _row(plan, item, rented),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(PackPlan plan, PackItem item, Set<String> rented, {VoidCallback? remove}) => PackRow(
    item: item,
    look: plan.lookOf(item),
    packed: plan.isIn(item),
    rented: rented.contains(item.id),
    onRemove: remove,
    onToggle: (glyph) => _toggle(plan, item, glyph),
    onLetGo: (from, glyph, landed) {
      final look = plan.lookOf(item);
      final a = _toSky(GearGlyphFrame.of(look, from));
      final b = _toSky(GearGlyphFrame.of(look, glyph));
      a == null || b == null ? landed() : _motion.sendHome(item.id, look, a, b, landed);
    },
  );
}

/// What the list was made for, and the two ways to use it.
class _Intro extends StatelessWidget {
  const _Intro({required this.trek, required this.month, required this.booked});

  final Trek trek;
  final int month;
  final bool booked;

  @override
  Widget build(BuildContext context) {
    final conditions = PackingList.conditionsFor(trek, month);
    final expect = [
      if (conditions.contains(GearWhen.snow)) 'snow',
      if (conditions.contains(GearWhen.monsoon)) 'rain',
      if (conditions.contains(GearWhen.high)) 'nights above 3,500 m',
    ];
    final made =
        'For ${Format.month(month)}'
        '${expect.isEmpty ? '' : ': ${expect.join(' and ')}'}.';
    return Text(
      '$made ${booked ? '' : 'Book a date and the list follows it. '}'
      'Tap a thing to pack it, or hold it and carry it to the bag.',
      style: Type.small.soft(context),
    );
  }
}
