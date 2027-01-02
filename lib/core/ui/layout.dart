import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/fade.dart';
import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../motion/travel.dart';
import '../scenery/diorama.dart';
import '../scenery/scene_spec.dart';
import '../theme/palette.dart';
import '../theme/space.dart';
import '../theme/type.dart';
import 'controls.dart';
import 'snug_text.dart';

/// The frame of a pushed screen: back button, title, scrolling body, and an
/// optional action that stays in reach of a thumb.
class TrailPage extends StatelessWidget {
  const TrailPage({
    required this.title,
    required this.children,
    this.lede,
    this.actions = const [],
    this.bottom,
    this.padding,
    this.spacing = 0,
    this.controller,
    this.onBack,
    super.key,
  });

  final String title;

  /// One line under the title, when the title alone does not explain the page.
  final String? lede;
  final List<Widget> children;
  final List<Widget> actions;
  final Widget? bottom;

  /// Around [children]. The page's own margin when left out.
  final EdgeInsets? padding;
  final double spacing;
  final ScrollController? controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: bottom == null || needsRoomToWrite(context)
        ? null
        : BottomDock(child: bottom!),
    body: CustomScrollView(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        TrailBar(title: title, actions: actions, onBack: onBack),
        SliverToBoxAdapter(
          child: Padding(
            padding: Space.pageOf(context).copyWith(top: 4, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: SnugText(title, lines: null, style: Type.display.ink(context)),
                ),
                if (lede != null) ...[
                  const SizedBox(height: 8),
                  Text(lede!, style: Type.body.soft(context)),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: (padding ?? Space.pageOf(context)).copyWith(
            bottom: 32 + (bottom == null ? MediaQuery.paddingOf(context).bottom : 0),
          ),
          sliver: _Blocks(children, spacing: spacing),
        ),
      ],
    ),
  );
}

/// The blocks of a page, one under another.
///
/// To a screen reader each is a place of its own, and inside it every text
/// too. Otherwise all loose texts of a block would be read first, in one
/// breath, and then the fields and buttons they belong to.
///
/// One with a key stays the same block when others come or go above it, with what
/// is written in it and what is moving there.
class _Blocks extends StatelessWidget {
  const _Blocks(this.children, {required this.spacing});

  final List<Widget> children;
  final double spacing;

  static Key? _keyOf(Widget child) => child.key == null ? null : ValueKey(child.key);

  @override
  Widget build(BuildContext context) {
    assert(!debugItemsHaveDuplicateKeys(children));
    return SliverList.separated(
      itemCount: children.length,
      itemBuilder: (_, i) => Semantics(
        key: _keyOf(children[i]),
        container: true,
        explicitChildNodes: true,
        child: children[i],
      ),
      findItemIndexCallback: (key) {
        final at = children.indexWhere((child) => _keyOf(child) == key);
        return at < 0 ? null : at;
      },
      separatorBuilder: (_, _) => SizedBox(height: spacing),
    );
  }
}

/// The frame of a tab's first screen. Content runs on under the ridge bar.
///
/// Pass [header] to replace the plain title with something of your own, such as
/// a diorama; it is a sliver and sits above everything else.
class TabPage extends StatelessWidget {
  const TabPage({
    this.title = '',
    this.lede,
    this.children = const [],
    this.slivers = const [],
    this.header,
    this.actions = const [],
    this.onRefresh,
    this.controller,
    this.spacing = 0,
    super.key,
  });

  final String title;
  final String? lede;

  /// Laid out one under another inside the page margin.
  final List<Widget> children;

  /// Anything that needs to manage its own margins, after [children].
  final List<Widget> slivers;
  final Widget? header;
  final List<Widget> actions;

  /// Pull down to run this. The sun comes up while it does.
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;
  final double spacing;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: header == null ? _UnderTheClock(title: title, child: _list(context)) : _list(context),
  );

  Widget _list(BuildContext context) => CustomScrollView(
    controller: controller,
    physics: onRefresh == null ? null : SunRefresh.physics,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: [
      ?header,
      if (onRefresh != null)
        SunRefresh(
          onRefresh: onRefresh!,
          inset: header == null ? MediaQuery.paddingOf(context).top : 0,
        ),
      if (header == null) _Covered(MediaQuery.paddingOf(context).top + _UnderTheClock.bar),
      if (header == null)
        SliverToBoxAdapter(
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: Space.pageOf(context).copyWith(top: 14, bottom: 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Someone without this tab has it open as a page.
                  if (Navigator.of(context).canPop()) ...[
                    RoundAction(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: SnugText(title, lines: null, style: Type.display.ink(context)),
                          ),
                          if (lede != null) ...[
                            const SizedBox(height: 6),
                            Text(lede!, style: Type.body.soft(context)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  for (final a in actions) ...[const SizedBox(width: 8), a],
                ],
              ),
            ),
          ),
        ),
      if (children.isNotEmpty)
        SliverPadding(
          padding: Space.pageOf(context),
          sliver: _Blocks(children, spacing: spacing),
        ),
      ...slivers,
      SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24)),
    ],
  );
}

/// Keeps what scrolls up a [TabPage] without a picture from running into the
/// phone's clock, and says which page this is once its big title has gone.
class _UnderTheClock extends StatefulWidget {
  const _UnderTheClock({required this.title, required this.child});

  /// The height of the bar below the clock.
  static const bar = 46.0;

  final String title;
  final Widget child;

  @override
  State<_UnderTheClock> createState() => _UnderTheClockState();
}

class _UnderTheClockState extends State<_UnderTheClock> {
  /// How far the page has gone. Below nought while it is pulled down, and then
  /// the sun that rises there is not to be covered.
  bool _isMoved = false, _isPastTitle = false;

  bool _see(ScrollMetrics at) {
    final isMoved = at.pixels > 0, isPastTitle = at.pixels > 56;
    if (isMoved != _isMoved || isPastTitle != _isPastTitle) {
      setState(() {
        _isMoved = isMoved;
        _isPastTitle = isPastTitle;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final clock = MediaQuery.paddingOf(context).top;
    final ground = context.palette.ground;
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (moved) => moved.depth == 0 && _see(moved.metrics),
      child: Stack(
        children: [
          widget.child,
          if (_isMoved)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: clock,
              child: ColoredBox(color: ground),
            ),
          Positioned(
            top: clock,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: Motion.quick,
              transitionBuilder: plainFade,
              child: !_isPastTitle
                  ? const SizedBox(height: _UnderTheClock.bar)
                  : ExcludeSemantics(
                      child: Container(
                        height: _UnderTheClock.bar,
                        color: ground,
                        alignment: Alignment.centerLeft,
                        padding: Space.pageOf(context),
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: Text(
                            widget.title,
                            style: Type.heading.ink(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Takes no room itself, but says that [extent] at the top of the page lies
/// under a bar. Whatever is scrolled into view then stops below it, also when a
/// screen reader or a keyboard asks for it.
class _Covered extends LeafRenderObjectWidget {
  const _Covered(this.extent);

  final double extent;

  @override
  _RenderCovered createRenderObject(BuildContext context) => _RenderCovered(extent);

  @override
  void updateRenderObject(BuildContext context, _RenderCovered sliver) => sliver.extent = extent;
}

class _RenderCovered extends RenderSliver {
  _RenderCovered(this._extent);

  double _extent;
  set extent(double value) {
    if (value == _extent) return;
    _extent = value;
    markNeedsLayout();
  }

  @override
  void performLayout() => geometry = SliverGeometry(maxScrollObstructionExtent: _extent);
}

/// A slim bar whose title appears only after the big one has scrolled away.
class TrailBar extends StatelessWidget {
  const TrailBar({required this.title, this.actions = const [], this.onBack, super.key});

  final String title;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final canPop = Navigator.of(context).canPop() || onBack != null;
    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      backgroundColor: c.ground,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      toolbarHeight: 60,
      titleSpacing: Space.sideOf(context),
      title: Row(
        children: [
          if (canPop) ...[
            RoundAction(
              icon: Icons.arrow_back_rounded,
              label: 'Back',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(child: _LateTitle(title)),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

class _LateTitle extends StatefulWidget {
  const _LateTitle(this.title);

  final String title;

  @override
  State<_LateTitle> createState() => _LateTitleState();
}

class _LateTitleState extends State<_LateTitle> {
  ScrollPosition? _p;
  bool _show = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _p?.removeListener(_check);
    _p = Scrollable.maybeOf(context)?.position?..addListener(_check);
  }

  void _check() {
    final show = (_p?.pixels ?? 0) > 52;
    if (show != _show) setState(() => _show = show);
  }

  @override
  void dispose() {
    _p?.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedSlide(
      offset: Offset(0, _show ? 0 : .5),
      duration: Motion.base,
      curve: Motion.ascend,
      child: AnimatedOpacity(
        opacity: _show ? 1 : 0,
        duration: Motion.quick,
        child: Text(
          widget.title,
          style: Type.heading.ink(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}

/// Whether somebody is writing and the keyboard leaves so little of the page that
/// the button at its foot should make room for their words. It is back as soon as
/// the keyboard has gone.
bool needsRoomToWrite(BuildContext context) {
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  final letters = MediaQuery.textScalerOf(context).scale(16) / 16;
  return keyboard > 0 && MediaQuery.sizeOf(context).height - keyboard < 90 + 195 * letters;
}

/// Holds the main action at the bottom of a screen, above the home indicator.
class BottomDock extends StatelessWidget {
  const BottomDock({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: Space.pageOf(context)
              // A page does not lift what stands at its bottom over the keyboard.
              .copyWith(top: 12, bottom: 4 + MediaQuery.viewInsetsOf(context).bottom),
          // It is as high as what stands in it, however much room a page offers.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [child],
          ),
        ),
      ),
    );
  }
}

/// A heading inside a screen, with room for one small action. The action drops
/// below the title where the two do not fit beside each other.
class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    this.action,
    this.onAction,
    this.padding = const EdgeInsets.only(top: 30, bottom: 12),
    super.key,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: SnugText(title, lines: null, style: Type.title.ink(context)),
    );
    final action = this.action;
    if (action == null) return Padding(padding: padding, child: heading);
    return LayoutBuilder(
      builder: (context, box) {
        final needed =
            _width(context, title, Type.title) + _gap + _width(context, action, Type.smallStrong);
        if (needed > box.maxWidth - padding.horizontal) {
          return Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading,
                _action(
                  context,
                  action,
                  const EdgeInsets.only(top: 14, right: _gap, bottom: 14),
                  isBelow: true,
                ),
              ],
            ),
          );
        }
        // A finger needs more height than the word has. It comes out of the
        // space above, so that titles with and without an action sit alike.
        final borrowed = math.min(padding.top, 18.0);
        return Padding(
          padding: padding.copyWith(top: padding.top - borrowed),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: heading),
              _action(context, action, EdgeInsets.fromLTRB(_gap, 10 + borrowed, 0, 2)),
            ],
          ),
        );
      },
    );
  }

  Widget _action(BuildContext context, String action, EdgeInsets padding, {bool isBelow = false}) =>
      Pressable(
        onTap: onAction,
        label: '$action, $title',
        // "All" is a short word for a finger to find.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48),
          child: Padding(
            padding: padding,
            child: Text(
              action,
              textAlign: isBelow ? TextAlign.start : TextAlign.end,
              style: Type.smallStrong.copyWith(color: context.palette.sunInk),
            ),
          ),
        ),
      );

  static double _width(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }
}

/// A plain surface to group things that belong together. Prefer whitespace; use
/// this when the group is a single object.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.label,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? context.palette.surface,
        borderRadius: Corners.cardAll,
      ),
      child: Padding(padding: padding, child: child),
    );
    return onTap == null
        ? box
        : Pressable(
            onTap: onTap,
            depth: .018,
            label: label,
            focusRadius: Corners.cardAll,
            child: box,
          );
  }
}

/// One line of a list: what it is, a detail, and where it leads.
class TrailRow extends StatelessWidget {
  const TrailRow({
    required this.title,
    this.detail,
    this.leading,
    this.icon,
    this.trailing,
    this.onTap,
    this.selected,
    this.danger = false,
    super.key,
  });

  final String title;
  final String? detail;
  final Widget? leading;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// For a row that is one of a choice: whether it is the chosen one. It then
  /// ends in a tick, or in nothing, instead of an arrow.
  final bool? selected;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            if (leading != null || icon != null) ...[
              leading ?? Icon(icon, size: 24, color: danger ? c.danger : c.inkSoft),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SnugText(
                    title,
                    lines: null,
                    style: Type.bodyStrong.copyWith(color: danger ? c.danger : c.ink, height: 1.25),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 3),
                    SnugText(detail!, lines: null, style: Type.small.soft(context)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            if (trailing == null && (selected ?? false)) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_rounded, color: c.good, size: 22),
            ],
            if (trailing == null && selected == null && onTap != null) ...[
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 22),
            ],
          ],
        ),
      ),
    );
    return onTap == null
        ? row
        : Pressable(onTap: onTap, depth: .015, selected: selected, child: row);
  }
}

/// A group of [TrailRow]s on one surface with hairlines between.
class RowGroup extends StatelessWidget {
  const RowGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
    child: Column(
      children: [
        for (final (i, w) in children.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
          w,
        ],
      ],
    ),
  );
}

/// A number with its unit and what it measures.
class Figure extends StatelessWidget {
  const Figure({
    required this.value,
    required this.label,
    this.unit = '',
    this.size = 28,
    this.color,
    super.key,
  });

  final String value;
  final String unit;
  final String label;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: value,
            style: Type.figure(size).copyWith(color: color ?? context.palette.ink),
            children: [
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' $unit',
                  style: Type.figure(
                    size * .56,
                    weight: 560,
                  ).copyWith(color: color ?? context.palette.inkSoft),
                ),
            ],
          ),
          maxLines: 1,
        ),
        const SizedBox(height: 5),
        Text(label, style: Type.small.soft(context)),
      ],
    ),
  );
}

/// Nothing here yet: a quiet place, what would fill it, and how to start.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.message,
    this.action,
    this.onAction,
    this.scene = quiet,
    super.key,
  });

  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final SceneSpec scene;

  static const quiet = SceneSpec(
    seed: 19,
    land: Landform.rolling,
    ground: Ground.meadow,
    flora: Flora.conifer,
    hour: 17.4,
    snowline: .8,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        SizedBox(
          width: 148,
          height: 178,
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: StoneBorder()),
            child: Diorama(scene: scene),
          ),
        ),
        const SizedBox(height: 22),
        Text(title, style: Type.title.ink(context), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text(message, style: Type.body.soft(context), textAlign: TextAlign.center),
        ),
        if (action != null) ...[
          const SizedBox(height: 20),
          SunButton(label: action!, onPressed: onAction, expand: false),
        ],
      ],
    ),
  );
}

/// Opens [builder] in a sheet that rises from the bottom and can be dragged away.
/// It lies over the whole app. In the navigator of a tab it would lie under the
/// tab bar, with its buttons out of reach.
Future<T?> showTrailSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  bool tall = false,
}) async {
  Object? answer;
  final given = await showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 420),
      reverseDuration: Duration(milliseconds: 240),
      curve: Motion.ascend,
    ),
    builder: (_) => _Sheet(
      onAnswer: (last) => answer = last,
      child: _AsWideAsTheSheet(
        builder: (context) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .88,
              minHeight: tall ? MediaQuery.sizeOf(context).height * .7 : 0,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) ...[
                    Semantics(
                      header: true,
                      child: SnugText(title, lines: null, style: Type.title.ink(context)),
                    ),
                    const SizedBox(height: 16),
                  ],
                  builder(context),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return given ?? answer as T?;
}

/// Closes the sheet that [context] lies in once there was time to read the last
/// words on it. [answer] is what [showTrailSheet] returns, even to somebody who
/// is faster and closes it by hand.
void closeSheetSoon(BuildContext context, [Object? answer]) =>
    context.findAncestorStateOfType<_SheetState>()!._closeSoon(answer);

class _Sheet extends StatefulWidget {
  const _Sheet({required this.onAnswer, required this.child});

  final ValueChanged<Object?> onAnswer;
  final Widget child;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  Timer? _closing;

  void _closeSoon(Object? answer) {
    widget.onAnswer(answer);
    setState(() => _closing ??= Timer(Motion.settle + Motion.base, _close));
  }

  void _close() {
    final sheet = ModalRoute.of(context)!, navigator = Navigator.of(context);
    if (sheet.isCurrent) {
      navigator.pop();
    } else if (sheet.isActive) {
      // Something else has come up over it, a call for help perhaps.
      navigator.removeRoute(sheet);
    }
    // Or they were faster. While it sinks it is still here, and closing it twice
    // would take the page below it as well.
  }

  @override
  void dispose() {
    _closing?.cancel();
    super.dispose();
  }

  // It is decided: "Keep the trip" comes too late now.
  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _closing != null, child: widget.child);
}

/// On a tablet a sheet is narrower than the screen. What lies in it should
/// measure itself by the sheet.
class _AsWideAsTheSheet extends StatelessWidget {
  const _AsWideAsTheSheet({required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = math.min(media.size.width, Space.widest);
    return MediaQuery(
      data: media.copyWith(size: Size(width, media.size.height)),
      child: Builder(builder: builder),
    );
  }
}

/// A short message about something that just happened.
void showToast(
  BuildContext context,
  String message, {
  IconData? icon,
  String? action,
  VoidCallback? onAction,
}) {
  final c = context.palette;
  ScaffoldMessenger.of(context)
    // Not only the one on show: while that goes, another may wait its turn.
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        // Left to itself, Flutter keeps a message with an action up for good, and
        // it lies over the button at the bottom of every page that comes after.
        persist: action != null && MediaQuery.accessibleNavigationOf(context),
        duration: Duration(seconds: action == null ? 4 : 8),
        content: Row(
          children: [
            if (icon != null) ...[Icon(icon, color: c.sun, size: 21), const SizedBox(width: 11)],
            Expanded(child: Text(message)),
          ],
        ),
        action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
      ),
    );
}

/// Takes every message away at once: what it offers to undo is over and done
/// with.
void dropToasts(ScaffoldMessengerState messages) => messages
  ..clearSnackBars()
  ..removeCurrentSnackBar();
