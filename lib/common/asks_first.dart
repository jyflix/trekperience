import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Around a page that holds something nobody has sent or saved yet. Whoever goes
/// back is asked first.
///
/// And so is whoever opens a tab from outside, by the app's icon or by a
/// reminder. That closes every page, and the words would be gone with them.
class AsksFirst extends StatefulWidget {
  const AsksFirst({
    required this.isUnsaved,
    required this.ask,
    required this.child,
    this.onBack,
    super.key,
  });

  final bool isUnsaved;

  /// Asks them, and leaves the page if they want to. Done when they have answered.
  final AsyncCallback ask;

  /// What going back does instead while there is still a step to go back to.
  final VoidCallback? onBack;
  final Widget child;

  static final _open = <_AsksFirstState>[];
  static Iterable<_AsksFirstState> get _unsaved =>
      _open.where((page) => page.widget.isUnsaved && (page._route?.isActive ?? false));

  /// Whether something would be lost if every page were closed.
  static bool get wouldLose => _unsaved.isNotEmpty;

  /// Brings the page back that would lose something, and has it ask. Goes on with
  /// [then] if they leave it. False when there is no such page.
  static bool holdsBack(VoidCallback then) {
    final page = _unsaved.lastOrNull;
    if (page == null) return false;
    Navigator.of(page.context).popUntil((top) => top == page._route);
    unawaited(page._askBefore(then));
    return true;
  }

  @override
  State<AsksFirst> createState() => _AsksFirstState();
}

class _AsksFirstState extends State<AsksFirst> {
  ModalRoute<Object?>? _route;

  @override
  void initState() {
    super.initState();
    AsksFirst._open.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    AsksFirst._open.remove(this);
    super.dispose();
  }

  Future<void> _askBefore(VoidCallback then) async {
    await widget.ask();
    // By then the page knows that there is nothing left to lose, or has gone.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !widget.isUnsaved) then();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.isUnsaved,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) (widget.onBack ?? widget.ask)();
    },
    child: widget.child,
  );
}
