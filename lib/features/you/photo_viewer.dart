import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import 'photo_album.dart';

/// The photos at full size, one beside the other. Pinch to come closer.
///
/// Comes back with the photo to take off the line, if there is one.
Future<String?> openPhotos(
  BuildContext context,
  List<String> photos,
  int first, {
  required bool canRemove,
}) => Navigator.of(context, rootNavigator: true).push<String>(
  PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: Motion.settle,
    reverseTransitionDuration: Motion.base,
    pageBuilder: (_, _, _) => _PhotoViewer(photos: photos, first: first, canRemove: canRemove),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Motion.cross),
      child: child,
    ),
  ),
);

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.first, required this.canRemove});

  final List<String> photos;
  final int first;
  final bool canRemove;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _pages = PageController(initialPage: widget.first);
  late var _at = widget.first;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int by) => Motion.reduced(context)
      ? _pages.jumpToPage(_at + by)
      : _pages.animateToPage(_at + by, duration: Motion.base, curve: Motion.ascend);

  @override
  Widget build(BuildContext context) {
    final count = widget.photos.length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Semantics(
              image: true,
              label: 'Photo ${_at + 1} of $count',
              onIncrease: _at < count - 1 ? () => _go(1) : null,
              onDecrease: _at > 0 ? () => _go(-1) : null,
              child: PageView.builder(
                controller: _pages,
                itemCount: count,
                onPageChanged: (page) => setState(() => _at = page),
                itemBuilder: (_, i) => InteractiveViewer(
                  maxScale: 4,
                  child: HeroMode(
                    enabled: !Motion.reduced(context),
                    child: Hero(
                      tag: 'journal-${widget.photos[i]}',
                      // As large as the screen from the start: the file may
                      // still be loading when it takes off.
                      child: SizedBox.expand(
                        child: JournalPhoto(widget.photos[i], fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    RoundAction(
                      icon: Icons.close_rounded,
                      label: 'Close',
                      onScene: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        count > 1 ? '${_at + 1} of $count' : '',
                        textAlign: TextAlign.center,
                        style: Type.smallStrong.copyWith(color: Colors.white),
                      ),
                    ),
                    if (widget.canRemove)
                      RoundAction(
                        icon: Icons.delete_outline_rounded,
                        label: 'Remove this photo',
                        onScene: true,
                        onPressed: () => Navigator.pop(context, widget.photos[_at]),
                      )
                    else
                      const SizedBox(width: 46),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
