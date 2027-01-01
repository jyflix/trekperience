import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../core/motion/motion.dart';
import '../../core/scenery/noise.dart' show clamp01, lerp;
import 'climb_painter.dart';
import 'sky_bar.dart';
import 'walk_plan.dart';

/// Ties the walk to the scroll: reading down the days climbs the hill.
///
/// The line someone reads at starts at the top of the days and ends at their
/// foot, so that the first day and the last both get their turn.
class WalkReader {
  WalkReader({required this.plan, required this.scroll})
    : days = [for (final _ in plan.days) GlobalKey()] {
    scroll.addListener(_follow);
  }

  final WalkPlan plan;
  final ScrollController scroll;

  /// For the list of days, and for each day in it.
  final list = GlobalKey();
  final List<GlobalKey> days;

  /// Where the reader is on the walk.
  final spot = ValueNotifier<WalkSpot>((day: 0, km: 0, read: 0));

  /// What the bar above has to blend into.
  final sky = ValueNotifier<SkyBelow>((hour: climbHour(0), near: 0));

  double _bar = 0, _strip = 0, _view = 0;

  /// Height of the strip that pins under the bar.
  double get strip => _strip;

  /// The scroll offset at which the strip comes to rest under the bar.
  double? _docksAt;
  double _length = 0;

  /// How far someone scrolls from the first step to the last.
  double get _road => math.max(_length - _view, _length * .6);

  /// Called while the page is laid out, with the height of the folded bar, of
  /// the strip under it, and of the whole page.
  void layOut({required double bar, required double strip, required double page}) {
    _bar = bar;
    _strip = strip;
    _view = page - bar - strip;
    _measureSoon();
  }

  void _measureSoon() => WidgetsBinding.instance.addPostFrameCallback((_) => measure());

  RenderBox? get _list => _boxOf(list);

  RenderBox? _boxOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  /// Reads the page as it is laid out now.
  void measure() {
    if (_gone || !scroll.hasClients) return;
    final box = _list;
    if (box == null) return;
    final top = box.localToGlobal(Offset.zero, ancestor: RenderAbstractViewport.of(box)).dy;
    _docksAt = scroll.offset + top - _bar - _strip;
    _length = box.size.height;
    _place();
  }

  void _follow() {
    _place();
    // A section above may have grown since, and sections far below are only
    // placed roughly until they come near.
    _measureSoon();
  }

  void _place() {
    final docksAt = _docksAt;
    if (docksAt == null || _length == 0 || !scroll.hasClients) return;
    final gone = scroll.offset - docksAt;
    final read = clamp01(gone / _road);
    final at = _spotAt(read);
    if (at != null) spot.value = at;
    sky.value = (
      hour: climbHour(read),
      near: gone < 0 ? clamp01(1 + gone / 90) : clamp01(1 - (gone - _length - _strip) / 160),
    );
  }

  WalkSpot? _spotAt(double read) {
    final y = read * _length;
    for (final (i, day) in plan.days.indexed) {
      final (:top, :height) = _extent(i) ?? (top: double.infinity, height: 0.0);
      if (top.isInfinite) return null;
      if (y > top + height && i < plan.days.length - 1) continue;
      final share = clamp01((y - top) / math.max(1, height));
      return (day: i, km: lerp(day.fromKm, day.toKm, share), read: read);
    }
    return null;
  }

  ({double top, double height})? _extent(int day) {
    final box = _boxOf(days[day]), list = _list;
    if (box == null || list == null) return null;
    return (top: box.localToGlobal(Offset.zero, ancestor: list).dy, height: box.size.height);
  }

  /// Scrolls until the walker stands at the beginning of [day].
  void goToDay(int day, {required bool still}) {
    final extent = _extent(day);
    if (extent == null) return;
    // A little way in, so that it is this day that lights up and not the one
    // before it.
    _scrollTo(extent.top + math.min(24, extent.height * .2), still: still);
  }

  /// Puts the walker at [km]: at once, as under a finger, or gliding there.
  void goToKm(double km, {bool glide = false}) {
    final day = plan.dayAt(km);
    final extent = _extent(day);
    if (extent == null) return;
    final d = plan.days[day];
    final share = d.toKm > d.fromKm ? (km - d.fromKm) / (d.toKm - d.fromKm) : 0.0;
    _scrollTo(extent.top + extent.height * clamp01(share), still: !glide);
  }

  void _scrollTo(double y, {required bool still}) {
    final docksAt = _docksAt;
    if (docksAt == null || _length == 0) return;
    final to = (docksAt + y / _length * _road).clamp(
      scroll.position.minScrollExtent,
      scroll.position.maxScrollExtent,
    );
    if (still) {
      scroll.jumpTo(to);
    } else {
      scroll.animateTo(to, duration: const Duration(milliseconds: 700), curve: Motion.cross);
    }
  }

  bool _gone = false;

  void dispose() {
    _gone = true;
    scroll.removeListener(_follow);
    spot.dispose();
    sky.dispose();
  }
}
