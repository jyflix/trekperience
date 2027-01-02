import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/stamp_art.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/bookings.dart';
import '../../data/store/journal.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'bent_page.dart';
import 'book_pages.dart';
import 'book_painter.dart';
import 'seen_stamps.dart';
import 'stamper.dart';

/// The passport itself. It opens at the newest stamps, its pages follow a
/// finger, and a stamp nobody has seen yet is struck while you watch.
class PassportBook extends ConsumerStatefulWidget {
  const PassportBook({required this.me, super.key});

  final AppUser me;

  @override
  ConsumerState<PassportBook> createState() => _PassportBookState();
}

class _PassportBookState extends ConsumerState<PassportBook> with TickerProviderStateMixin {
  late final _turn = AnimationController.unbounded(vsync: this)
    ..addListener(_follow)
    ..addStatusListener(_onTurnStatus);
  late final _strike = AnimationController(vsync: this, duration: Strike.duration)
    ..addListener(_onStrike)
    ..addStatusListener(_onStrikeStatus);
  final _pose = ValueNotifier(const BookPose.at(0));

  var _leaves = <BookLeaf>[];
  final _arts = <StampArt>[];
  LeafImages? _images;
  Object? _laidOutFor;
  Size _page = Size.zero;

  PlacedStamp? _struck;
  bool _hasHit = false;
  bool _hasOpened = false;

  /// The page it is turning to, or lies open at.
  int _goal = 0;

  /// Where the free edge of the page was when a finger took it.
  double? _heldEdge;
  double _heldBy = 0;

  static final _letGo = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 520),
  );

  int get _last => _leaves.length - 1;

  bool get _isResting => !_turn.isAnimating && _heldEdge == null;

  @override
  void dispose() {
    _turn.dispose();
    _strike.dispose();
    _pose.dispose();
    _clear();
    super.dispose();
  }

  void _clear() {
    _images?.clear();
    for (final leaf in _leaves) {
      leaf.dispose();
    }
    for (final art in _arts) {
      art.dispose();
    }
    _arts.clear();
    _leaves = [];
  }

  // Pages

  void _layOut(
    double width,
    double density, {
    required Passport passport,
    required Map<String, Trek?> treks,
    required Trip? next,
    required bool feet,
  }) {
    final key = (width, passport, feet, widget.me, next?.booking.id, density);
    if (key == _laidOutFor) return;
    _laidOutFor = key;
    _page = Size(width, width * 1.335);
    final fresh = {for (final stamp in ref.read(freshStampsProvider)) stamp.trekId};
    _clear();
    _images = LeafImages(density: density);

    final pages = BookPages(size: _page, me: widget.me, passport: passport, feet: feet);
    final placed = <PlacedStamp>[];
    for (final stamp in passport.stamps.reversed) {
      final trek = treks[stamp.trekId];
      if (trek == null) continue;
      final art = StampArt(trek, stamp.date, times: stamp.times, feet: feet);
      _arts.add(art);
      placed.add(
        PlacedStamp(stamp: stamp, art: art, area: pages.spot(placed.length % BookPages.perPage)),
      );
    }
    final Awaited? awaited = next == null || treks.containsKey(next.trek.id)
        ? null
        : (trek: next.trek, start: next.batch.start);
    _leaves = [
      pages.cover(),
      pages.holder(),
      if (placed.isEmpty)
        pages.blank()
      else
        for (var i = 0; i * BookPages.perPage <= placed.length; i++)
          pages.stamps(
            placed.skip(i * BookPages.perPage).take(BookPages.perPage).toList(),
            number: i + 1,
            fresh: fresh,
            awaited: (i + 1) * BookPages.perPage > placed.length ? awaited : null,
          ),
    ];
    _goal = math.min(_goal, _last);
    _pose.value = BookPose.at(_goal);
    if (_struck case final old?) {
      _struck = placed.where((stamp) => stamp.stamp.trekId == old.stamp.trekId).firstOrNull;
    }
  }

  /// The page of a stamp, or of the newest one.
  int _pageOf([String? trekId]) {
    final at = _leaves.lastIndexWhere(
      (leaf) => trekId == null
          ? leaf.stamps.isNotEmpty
          : leaf.stamps.any((placed) => placed.stamp.trekId == trekId),
    );
    return at < 0 ? _last : at;
  }

  // Turning

  void _follow() {
    final pose = _pose.value;
    _pose.value = BookPose(
      from: pose.from,
      to: pose.to,
      t: _turn.value.clamp(0.0, 1.0),
      pulled: pose.pulled,
    );
  }

  void _onTurnStatus(AnimationStatus status) {
    if (status.isAnimating || _heldEdge != null) return;
    _rest();
  }

  void _rest() {
    setState(() => _pose.value = BookPose.at(_goal));
    _images?.clear();
    _strikeNext();
  }

  void _open() {
    if (_hasOpened) return;
    _hasOpened = true;
    _goTo(_pageOf(ref.read(freshStampsProvider).firstOrNull?.trekId), isOpening: true);
  }

  void _goTo(int page, {bool isOpening = false}) {
    final now = _pose.value.page;
    final goal = _goal = page.clamp(0, _last);
    if (goal == now) return _strikeNext();
    if (Motion.reduced(context)) return _rest();
    final forward = goal > now;
    setState(() {
      _pose.value = BookPose(
        from: math.min(now, goal),
        to: math.max(now, goal),
        t: forward ? 0 : 1,
        pulled: .8,
      );
    });
    final leaves = (goal - now).abs();
    _turn.value = forward ? 0 : 1;
    _turn.animateTo(
      forward ? 1 : 0,
      duration: Duration(milliseconds: 560 + leaves * 250 + (isOpening ? 420 : 0)),
      // The closed book lies there for a moment first.
      curve: isOpening ? const Interval(.24, 1, curve: Curves.easeInOutCubic) : Motion.cross,
    );
  }

  void _step(int by) {
    Haptics.tick();
    _finish();
    _goTo(_goal + by);
  }

  /// Ends whatever is moving at once, for someone who will not wait.
  void _finish() {
    // One stamp can be followed by another.
    while (_strike.isAnimating) {
      _strike.value = 1;
    }
    _turn.stop();
    _pose.value = BookPose.at(_goal);
  }

  void _take(DragStartDetails drag) {
    _finish();
    _heldBy = 0;
    _heldEdge = double.nan;
    _pose.value = BookPose(
      from: _goal,
      to: _goal,
      t: 0,
      pulled: ((drag.localPosition.dy / _page.height) * 2 - 1).clamp(-1.0, 1.0),
    );
  }

  BentPage _paperOf(int leaf) => BentPage(
    size: _leaves[leaf].size,
    view: Offset(_page.width / 2, _page.height / 2),
    stiffness: _leaves[leaf].isStiff ? 1 : 0,
  );

  void _pull(DragUpdateDetails drag) {
    final pose = _pose.value;
    if (_heldEdge == null) return;
    if (pose.from == pose.to) {
      // The first move says which way it goes.
      final forward = drag.delta.dx < 0;
      final leaf = forward ? pose.from : pose.from - 1;
      if (drag.delta.dx == 0 || leaf < 0 || leaf >= _last) return;
      setState(() {
        _pose.value = BookPose(from: leaf, to: leaf + 1, t: forward ? 0 : 1, pulled: pose.pulled);
      });
      _heldEdge = _paperOf(leaf).edgeAt(forward ? 0 : 1);
      _heldBy = 0;
    }
    _heldBy += drag.delta.dx * 1.25;
    _turn.value = _paperOf(_pose.value.from).turnFor(_heldEdge! + _heldBy);
  }

  void _release(double velocity) {
    // Also called for every tap, and for a finger that scrolls the page.
    if (_heldEdge == null) return;
    _heldEdge = null;
    final pose = _pose.value;
    if (pose.from == pose.to) return _rest();
    final speed = -velocity / (_page.width * 1.6);
    // A page that is well on its way goes on by itself.
    final tip = _goal == pose.from ? .3 : .7;
    final side = pose.t + speed * .16 > tip ? 1.0 : 0.0;
    final goal = side == 1 ? pose.to : pose.from;
    if (goal != _goal) Haptics.tick();
    setState(() => _goal = goal);
    if (Motion.reduced(context)) return _rest();
    _turn.animateWith(
      SpringSimulation(_letGo, _turn.value, side, speed.clamp(-6.0, 6.0), snapToEnd: true),
    );
  }

  // Stamping

  /// Strikes the next waiting stamp: on this page if there is one, otherwise
  /// after turning to where it goes.
  void _strikeNext() {
    if (!_hasOpened || _strike.isAnimating) return;
    final waiting = {for (final stamp in ref.read(freshStampsProvider)) stamp.trekId};
    if (waiting.isEmpty) return;
    final here = _leaves[_goal].stamps.where((placed) => waiting.contains(placed.stamp.trekId));
    if (here.isEmpty) return;
    setState(() {
      _struck = here.first;
      _hasHit = false;
    });
    _strike.value = 0;
    Motion.reduced(context) ? _strike.value = 1 : _strike.forward();
  }

  void _onStrike() {
    if (_hasHit || _struck == null || !Strike.hasHit(_strike.value)) return;
    _hasHit = true;
    Haptics.strike();
    final seen = ref.read(seenStampsProvider.notifier);
    // The first time, everything older counts as seen along with it.
    seen.markSeen(
      ref.read(seenStampsProvider).isEmpty
          ? [for (final stamp in ref.read(passportProvider).stamps) stamp.trekId]
          : [_struck!.stamp.trekId],
    );
  }

  void _onStrikeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // Now that it is dry, it belongs to the page.
    setState(() {
      _struck = null;
      _laidOutFor = null;
    });
    final next = ref.read(freshStampsProvider).firstOrNull;
    if (next != null) _goTo(_pageOf(next.trekId));
  }

  @override
  Widget build(BuildContext context) {
    final passport = ref.watch(passportProvider);
    final treks = {
      for (final stamp in passport.stamps) stamp.trekId: ref.watch(trekByIdProvider(stamp.trekId)),
    };
    final next = ref.watch(nextTripProvider);
    final feet = ref.feet;
    if (!_hasOpened) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open();
      });
    }
    return LayoutBuilder(
      builder: (context, box) {
        final tall = (MediaQuery.sizeOf(context).height * .46).clamp(230.0, 420.0);
        // On a tablet a little less is enough to have room for both pages.
        final half = box.maxWidth / 2 - Space.gutter;
        _layOut(
          math.min(half < 290 ? box.maxWidth - 56 : half, tall),
          math.min(2.5, MediaQuery.devicePixelRatioOf(context)),
          passport: passport,
          treks: treks,
          next: next,
          feet: feet,
        );
        return _book(context, box.maxWidth);
      },
    );
  }

  Widget _book(BuildContext context, double maxWidth) {
    final width = _page.width;
    final spine = Offset((maxWidth - width) / 2, 14);
    // Where both pages have room, the open book lies in the middle. On a phone
    // the left one stays out of sight.
    final hasRoom = maxWidth / 2 - Space.gutter >= width;
    final openSpine = hasRoom ? Offset(maxWidth / 2, 14) : spine;
    final leaf = _leaves[_goal];
    return Column(
      children: [
        Semantics(
          container: true,
          label: leaf.spoken,
          value: leaf.title,
          onIncrease: _goal < _last ? () => _step(1) : null,
          onDecrease: _goal > 0 ? () => _step(-1) : null,
          increasedValue: _goal < _last ? _leaves[_goal + 1].title : null,
          decreasedValue: _goal > 0 ? _leaves[_goal - 1].title : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: _take,
            onHorizontalDragUpdate: _pull,
            onHorizontalDragEnd: (drag) => _release(drag.velocity.pixelsPerSecond.dx),
            onHorizontalDragCancel: () => _release(0),
            child: SizedBox(
              width: maxWidth,
              height: _page.height + 34,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: BookPainter(
                          leaves: _leaves,
                          images: _images!,
                          pose: _pose,
                          strike: _strike,
                          struck: _struck,
                          spine: spine,
                          openSpine: openSpine,
                          page: _page,
                          night: context.palette.night,
                        ),
                      ),
                    ),
                  ),
                  if (_isResting)
                    for (final placed in leaf.stamps)
                      Positioned.fromRect(
                        rect: placed.area.deflate(placed.area.width * .06).shift(openSpine),
                        child: Semantics(
                          button: true,
                          label: 'Open ${placed.art.trek.name} in your journal',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              Haptics.tap();
                              context.push(Routes.journalEntry(placed.stamp.logId));
                            },
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
        _Pager(title: leaf.title, page: _goal, count: _leaves.length, onStep: _step),
      ],
    );
  }
}

/// Turns pages for a thumb that would rather tap.
class _Pager extends StatelessWidget {
  const _Pager({
    required this.title,
    required this.page,
    required this.count,
    required this.onStep,
  });

  final String title;
  final int page, count;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: Space.sideOf(context) + 8),
    child: Row(
      children: [
        Opacity(
          opacity: page > 0 ? 1 : .35,
          child: RoundAction(
            icon: Icons.chevron_left_rounded,
            label: 'Previous page',
            onPressed: page > 0 ? () => onStep(-1) : null,
          ),
        ),
        Expanded(
          child: ExcludeSemantics(
            child: Column(
              children: [
                Text(title, textAlign: TextAlign.center, style: Type.label.ink(context)),
                Text(
                  page == 0 ? Format.plural(count - 1, 'page') : 'Page $page of ${count - 1}',
                  style: Type.caption.soft(context),
                ),
              ],
            ),
          ),
        ),
        Opacity(
          opacity: page < count - 1 ? 1 : .35,
          child: RoundAction(
            icon: Icons.chevron_right_rounded,
            label: 'Next page',
            onPressed: page < count - 1 ? () => onStep(1) : null,
          ),
        ),
      ],
    ),
  );
}
