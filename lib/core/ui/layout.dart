import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
    this.padding = Space.page,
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
  final EdgeInsets padding;
  final double spacing;
  final ScrollController? controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Expanded(
          child: CustomScrollView(
            controller: controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              TrailBar(title: title, actions: actions, onBack: onBack),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.gutter, 4, Space.gutter, 20),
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
                padding: padding.copyWith(
                  bottom: 32 + (bottom == null ? MediaQuery.paddingOf(context).bottom : 0),
                ),
                sliver: SliverList.separated(
                  itemCount: children.length,
                  itemBuilder: (_, i) => children[i],
                  separatorBuilder: (_, _) => SizedBox(height: spacing),
                ),
              ),
            ],
          ),
        ),
        if (bottom != null) BottomDock(child: bottom!),
      ],
    ),
  );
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
    body: CustomScrollView(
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
        if (header == null)
          SliverToBoxAdapter(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.gutter, 14, Space.gutter, 18),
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
            padding: Space.page,
            sliver: SliverList.separated(
              itemCount: children.length,
              itemBuilder: (_, i) => children[i],
              separatorBuilder: (_, _) => SizedBox(height: spacing),
            ),
          ),
        ...slivers,
        SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24)),
      ],
    ),
  );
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
      titleSpacing: Space.gutter,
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
          padding: const EdgeInsets.fromLTRB(Space.gutter, 12, Space.gutter, 4),
          child: child,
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
                _action(context, action, const EdgeInsets.only(top: 14, right: _gap, bottom: 14)),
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

  Widget _action(BuildContext context, String action, EdgeInsets padding) => Pressable(
    onTap: onAction,
    label: '$action, $title',
    child: Padding(
      padding: padding,
      child: Text(action, style: Type.smallStrong.copyWith(color: context.palette.sunInk)),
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
    this.danger = false,
    super.key,
  });

  final String title;
  final String? detail;
  final Widget? leading;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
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
                    Text(detail!, style: Type.small.soft(context)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            if (trailing == null && onTap != null) ...[
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 22),
            ],
          ],
        ),
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, depth: .015, child: row);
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
}) => showModalBottomSheet<T>(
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
              Semantics(header: true, child: Text(title, style: Type.title.ink(context))),
              const SizedBox(height: 16),
            ],
            builder(context),
          ],
        ),
      ),
    ),
  ),
);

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
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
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
