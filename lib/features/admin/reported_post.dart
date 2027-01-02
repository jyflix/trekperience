import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../domain/domain.dart';
import 'folding.dart';
import 'post_paper.dart';
import 'report_slips.dart';

/// How a post leaves the moderator's list.
enum WayOut {
  /// The slips drop off it and it goes back up to the campfire.
  kept,

  /// Folded in half and put away.
  folded,
}

/// A post with the reports stuck to it, and what can be done about it.
class ReportedPost extends StatefulWidget {
  const ReportedPost(
    this.post, {
    required this.foot,
    required this.leaving,
    required this.onFold,
    required this.onGone,
    super.key,
  });

  final Post post;
  final List<Widget> foot;

  /// Set once it has been dealt with. What is below begins to move up with
  /// [onFold], and stands still again with [onGone].
  final WayOut? leaving;
  final VoidCallback onFold, onGone;

  @override
  State<ReportedPost> createState() => _ReportedPostState();
}

class _ReportedPostState extends State<ReportedPost> with SingleTickerProviderStateMixin {
  late final AnimationController _out =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 980))
        ..addListener(() {
          final folds = _out.value >= (widget.leaving == WayOut.folded ? 0 : .56);
          if (folds && !_folds) widget.onFold();
          _folds = folds;
        })
        ..addStatusListener((status) {
          if (status.isCompleted) widget.onGone();
        });
  bool _folds = false;

  /// What can be done about it goes first: it has been done.
  late final _foot = Tween<double>(
    begin: 1,
    end: 0,
  ).animate(CurvedAnimation(parent: _out, curve: const Interval(0, .2)));
  late final _drop = CurvedAnimation(parent: _out, curve: const Interval(0, .62));
  late final _stay = Tween<double>(begin: 1, end: 0).animate(
    CurvedAnimation(
      parent: _out,
      curve: const Interval(.56, 1, curve: Motion.cross),
    ),
  );

  @override
  void initState() {
    super.initState();
    // It was scrolled away while it was leaving, and is back before the list
    // knows that it has gone.
    if (widget.leaving != null) _goneAfterThis();
  }

  @override
  void didUpdateWidget(ReportedPost old) {
    super.didUpdateWidget(old);
    if (old.leaving != null || widget.leaving == null) return;
    Motion.reduced(context) ? _goneAfterThis() : _out.forward();
  }

  void _goneAfterThis() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    widget.onFold();
    widget.onGone();
  });

  @override
  void dispose() {
    _drop.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final folded = widget.leaving == WayOut.folded;
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostPaper(widget.post),
        if (widget.post.reports.isNotEmpty)
          ReportSlips(widget.post.reports, drop: folded ? kAlwaysDismissedAnimation : _drop)
        else
          const SizedBox(height: 12),
      ],
    );
    return IgnorePointer(
      ignoring: widget.leaving != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (folded) Folding(t: _out, child: page) else _Rising(stay: _stay, child: page),
          _Rising(
            stay: _stay,
            child: FadeTransition(
              opacity: _foot,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...widget.foot, const SizedBox(height: 40)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Goes up and out while the space it took closes. Nothing is cut off before
/// that, so that the slips can fall as far as they like.
class _Rising extends StatelessWidget {
  const _Rising({required this.stay, required this.child});

  final Animation<double> stay;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: stay,
    builder: (_, child) => ClipRect(
      clipBehavior: stay.value < 1 ? Clip.hardEdge : Clip.none,
      child: Align(alignment: Alignment.bottomCenter, heightFactor: stay.value, child: child),
    ),
    child: FadeTransition(opacity: stay, child: child),
  );
}
