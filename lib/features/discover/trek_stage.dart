import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/map/india_map.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../domain/domain.dart';
import 'fold.dart';
import 'roadside.dart';
import 'stage_parts.dart';
import 'trek_deck.dart';
import 'way_out.dart';

/// The same treks twice: as stones beside a road, and as pins on the map of
/// India. Going from one to the other, every stone in sight shrinks and flies
/// to its own place in the country.
class TrekStage extends ConsumerStatefulWidget {
  const TrekStage({
    required this.treks,
    required this.month,
    required this.onMap,
    required this.onToggle,
    required this.heading,
    required this.arms,
    required this.wayOut,
    super.key,
  });

  /// In the order the road shows them.
  final List<Trek> treks;
  final int month;
  final bool onMap;
  final VoidCallback onToggle;

  /// Above the road; scrolls away with it.
  final Widget heading;
  final List<SignArm> arms;

  /// What to say when there are no [treks].
  final WayOut? wayOut;

  @override
  ConsumerState<TrekStage> createState() => _TrekStageState();
}

class _TrekStageState extends ConsumerState<TrekStage> with SingleTickerProviderStateMixin {
  late final _fold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
    reverseDuration: const Duration(milliseconds: 860),
    value: widget.onMap ? 1 : 0,
  );

  /// Everything beside the road that does not fly.
  late final _road = CurvedAnimation(
    parent: ReverseAnimation(_fold),
    curve: const Interval(.72, 1),
  );
  late final _country = CurvedAnimation(parent: _fold, curve: const Interval(.12, .62));

  final _scroll = ScrollController();
  final _stage = GlobalKey();
  final _grid = GlobalKey();
  String? _picked;

  /// Pins appear as the last stones land on them.
  bool _landed = false;

  /// The stones in sight at first have been planted.
  bool _arrived = false;

  /// Two ways to say "the whole country", so that the map hears it again after
  /// someone has dragged it about.
  bool _homeAgain = false;

  static const _signKey = 'signpost';

  /// The upper edge of the map button at rest, above the ridge bar.
  static const _switchTop = 54.0;

  /// The centre of the map's frame, which shows the same as no focus at all.
  static const MapFocus _middle = (lat: 22.7349, lng: 82.80684, zoom: 1.0);

  @override
  void initState() {
    super.initState();
    _landed = widget.onMap;
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrived = true);
    _fold
      ..addListener(() {
        final landed = _fold.value > .84;
        if (landed != _landed) setState(() => _landed = landed);
      })
      ..addStatusListener((status) {
        // The stones come off the pins where the map shows them, so a picked
        // place keeps the map's attention until they are home.
        setState(() => status.isDismissed ? _picked = null : null);
      });
  }

  @override
  void didUpdateWidget(TrekStage old) {
    super.didUpdateWidget(old);
    if (_picked != null && !widget.treks.any((trek) => trek.id == _picked)) _picked = null;
    if (old.onMap != widget.onMap) {
      if (widget.onMap) {
        _fold.forward();
      } else {
        _bringBack();
        if (_picked == null) _homeAgain = !_homeAgain;
        _fold.reverse();
      }
    } else if (!identical(old.treks, widget.treks) && !widget.onMap && _scroll.hasClients) {
      // A new question is answered from the head of the road.
      if (!_sameOrder(old.treks, widget.treks) && _scroll.offset > _headingExtent) {
        _scroll.jumpTo(math.max(0, _headingExtent - 12));
      }
    }
  }

  static bool _sameOrder(List<Trek> a, List<Trek> b) =>
      a.length == b.length && a.indexed.every((e) => e.$2.id == b[e.$1].id);

  double get _headingExtent => switch (_grid.currentContext?.findRenderObject()) {
    final RenderSliver grid when grid.attached => grid.constraints.precedingScrollExtent,
    _ => 0,
  };

  /// Scrolls the road, while nobody sees it, to the stone that was picked on
  /// the map.
  void _bringBack() {
    final at = widget.treks.indexWhere((trek) => trek.id == _picked);
    final stage = _stage.currentContext?.findRenderObject();
    if (at < 0 || stage is! RenderBox || !_scroll.hasClients) return;
    final place = _roadside(stage.size.width).stone(at);
    final view = _scroll.position;
    final seen = view.viewportDimension - MediaQuery.paddingOf(context).bottom;
    final target = _headingExtent + place.center.dy - seen / 2;
    _scroll.jumpTo(target.clamp(0.0, view.maxScrollExtent));
  }

  Roadside _roadside(double width) => Roadside(
    width: width,
    signHeight: Signpost.heightFor(context, widget.arms.length),
    letters: MediaQuery.textScalerOf(context).scale(19) / 19,
  );

  void _pick(String? id) => setState(() {
    if (id == null && _picked == null) _homeAgain = !_homeAgain;
    _picked = id;
  });

  @override
  void dispose() {
    _road.dispose();
    _country.dispose();
    _fold.dispose();
    _scroll.dispose();
    super.dispose();
  }

  MapFocus? get _focus {
    final trek = widget.treks.where((trek) => trek.id == _picked).firstOrNull;
    return trek == null ? null : (lat: trek.high.lat, lng: trek.high.lng, zoom: 3.4);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final bar = MediaQuery.paddingOf(context).bottom;
      final deck = TrekDeck.heightFor(context);
      // The country keeps clear of the legend, and of the cards where there is
      // room to.
      final legend = _switchTop + 12 + MapLegend.heightFor(context, box.maxWidth);
      final room = box.maxHeight - bar;
      final padding = EdgeInsets.fromLTRB(
        14,
        12,
        14,
        bar + math.max(legend, math.min(deck + 8, room * .3)),
      );
      final fold = Fold(
        at: _fold,
        stage: _stage,
        placeOf: MapView(box.biggest, padding, _focus).placeOf,
      );
      final folded = _fold.isCompleted, open = _fold.isDismissed;
      return Stack(
        key: _stage,
        fit: StackFit.expand,
        children: [
          if (!open)
            FadeTransition(
              opacity: _country,
              child: IgnorePointer(ignoring: !folded, child: _map(context, padding, bar)),
            ),
          Offstage(
            offstage: folded,
            child: TickerMode(
              enabled: !folded,
              child: IgnorePointer(
                ignoring: !open,
                child: ExcludeSemantics(
                  excluding: !open,
                  child: _stones(context, fold, width: box.maxWidth, bar: bar),
                ),
              ),
            ),
          ),
          if (!open) _cards(context, bar, deck),
          _switch(bar, deck),
        ],
      );
    },
  );

  /// The [width] comes from outside: a builder among the slivers would build every
  /// stone in sight again with each frame of a scroll.
  Widget _stones(BuildContext context, Fold fold, {required double width, required double bar}) {
    final treks = widget.treks;
    final road = _roadside(width);
    final still = Motion.reduced(context);
    Widget fading(Widget child) => FadeTransition(opacity: _road, child: child);
    return CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: fading(
            Padding(
              padding: EdgeInsets.symmetric(horizontal: road.side),
              child: widget.heading,
            ),
          ),
        ),
        if (widget.wayOut case final way?)
          SliverToBoxAdapter(
            child: fading(
              Padding(
                padding: Space.pageOf(context),
                child: EmptyState(
                  title: way.title,
                  message: way.message,
                  action: way.action,
                  onAction: way.onAction,
                ),
              ),
            ),
          )
        else
          DecoratedSliver(
            decoration: RoadDecoration(
              signHeight: road.signHeight,
              letters: road.letters,
              palette: context.palette,
              fade: _road,
            ),
            sliver: SliverGrid(
              key: _grid,
              gridDelegate: RoadsideDelegate(signHeight: road.signHeight, letters: road.letters),
              delegate: SliverChildBuilderDelegate(
                childCount: treks.length + 1,
                findChildIndexCallback: (key) {
                  final id = (key as ValueKey<String>).value;
                  if (id == _signKey) return Roadside.signAt;
                  final at = treks.indexWhere((trek) => trek.id == id);
                  return at < 0 ? null : Roadside.childOf(at);
                },
                (context, i) {
                  if (i == Roadside.signAt) {
                    return KeyedSubtree(
                      key: const ValueKey(_signKey),
                      child: fading(Signpost(arms: widget.arms)),
                    );
                  }
                  final n = Roadside.stoneAt(i);
                  final stone = RoadsideStone(
                    trek: treks[n],
                    place: road.stone(n),
                    order: n,
                    month: widget.month,
                    rises: !_arrived,
                  );
                  return KeyedSubtree(
                    key: ValueKey(treks[n].id),
                    // Without movement the road fades instead of folding.
                    child: still
                        ? fading(stone)
                        : Folding(fold: fold, trek: treks[n], child: stone),
                  );
                },
              ),
            ),
          ),
        SliverPadding(padding: EdgeInsets.only(bottom: bar + 76)),
      ],
    );
  }

  Widget _map(BuildContext context, EdgeInsets padding, double bar) => Stack(
    fit: StackFit.expand,
    children: [
      IndiaMap(
        drawIn: false,
        padding: padding,
        selected: _picked,
        semanticLabel:
            'Map of India with ${widget.treks.length} treks. '
            'The list of stones has the same treks.',
        focus: _focus ?? (_homeAgain ? _middle : null),
        pins: [
          if (_landed)
            for (final trek in widget.treks)
              MapPin(
                id: trek.id,
                lat: trek.high.lat,
                lng: trek.high.lng,
                color: PinKind.of(trek, widget.month).color(context.palette),
                label: trek.name,
              ),
        ],
        onPin: (pin) => _pick(pin.id),
        // Tapping open country puts the cards away and steps back.
        onState: (_) => _pick(null),
      ),
      // Zoomed in, the land runs up to the filters.
      Align(
        alignment: Alignment.topCenter,
        child: Divider(height: 1, thickness: 1, color: context.palette.line),
      ),
      Positioned(
        top: 10,
        right: Space.gutter,
        child: RoundAction(
          icon: Icons.zoom_out_map_rounded,
          label: 'Show all of India',
          onPressed: () => _pick(null),
        ),
      ),
      Positioned(
        left: Space.gutter,
        right: Space.gutter,
        bottom: bar + _switchTop + 12,
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: _picked == null && widget.treks.isNotEmpty ? 1 : 0,
            duration: Motion.base,
            child: MapLegend(count: widget.treks.length),
          ),
        ),
      ),
    ],
  );

  Widget _cards(BuildContext context, double bar, double height) {
    final way = widget.wayOut;
    final picked = _picked;
    final shown = _fold.isCompleted && (picked != null || way != null);
    return Positioned(
      left: 0,
      right: 0,
      bottom: bar + 2,
      child: IgnorePointer(
        ignoring: !shown,
        child: AnimatedSlide(
          offset: Offset(0, shown || Motion.reduced(context) ? 0 : .5),
          duration: shown ? Motion.settle : Motion.base,
          curve: shown ? Motion.ascend : Motion.descend,
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: shown ? Motion.base : Motion.quick,
            child: way != null
                ? _wayOutCard(way)
                : picked == null
                ? SizedBox(height: height)
                : TrekDeck(
                    treks: [...widget.treks]..sort(_northToSouth),
                    selected: picked,
                    month: widget.month,
                    onSelect: _pick,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _wayOutCard(WayOut way) => Padding(
    padding: Space.pageOf(context).copyWith(bottom: 62),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(way.title, style: Type.heading.ink(context)),
          const SizedBox(height: 4),
          Text(way.message, style: Type.small.soft(context)),
          const SizedBox(height: 14),
          SunButton(label: way.action, onPressed: way.onAction),
        ],
      ),
    ),
  );

  /// Down the country region by region, so that swiping the cards travels
  /// instead of zigzagging.
  int _northToSouth(Trek a, Trek b) {
    if (a.region == b.region) return b.high.lat.compareTo(a.high.lat);
    double north(Trek trek) => widget.treks
        .where((other) => other.region == trek.region)
        .map((other) => other.high.lat)
        .reduce(math.max);
    return north(b).compareTo(north(a));
  }

  Widget _switch(double bar, double deck) {
    final up = widget.onMap && _picked != null;
    return AnimatedPositioned(
      duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
      curve: Motion.ascend,
      left: 0,
      right: 0,
      bottom: bar + (up ? deck + 12 : 4),
      child: Center(
        child: ViewSwitch(onMap: widget.onMap, onToggle: widget.onToggle),
      ),
    );
  }
}
