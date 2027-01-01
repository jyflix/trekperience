import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/motion/motion.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/journal.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'certificate_art.dart';

/// A certificate for a finished trek. A pencil draws it while they watch, then
/// it goes out as a picture.
class CertificateScreen extends ConsumerStatefulWidget {
  const CertificateScreen({required this.logId, super.key});

  final String logId;

  @override
  ConsumerState<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends ConsumerState<CertificateScreen>
    with SingleTickerProviderStateMixin {
  late final _drawing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6200),
  )..addListener(_feel);
  final _picture = GlobalKey();
  bool _isStruck = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_drawing.value == 0) {
      Motion.reduced(context) ? _drawing.value = 1 : _drawing.forward();
    }
  }

  @override
  void dispose() {
    _drawing.dispose();
    super.dispose();
  }

  void _feel() {
    if (_isStruck || _drawing.value < CertificateArt.struck) return;
    _isStruck = true;
    Haptics.strike();
  }

  Future<void> _share(Trek trek) async {
    // Nobody wants a picture of half a certificate.
    if (_drawing.value < 1) {
      _drawing.value = 1;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    await Outside.sharePicture(context, _picture, name: 'certificate-${trek.id}');
  }

  @override
  Widget build(BuildContext context) {
    final log = ref.watch(
      myLogsProvider.select((logs) => logs.where((log) => log.id == widget.logId).firstOrNull),
    );
    final trek = log == null ? null : ref.watch(trekByIdProvider(log.trekId));
    final me = ref.watch(currentUserProvider);
    final expedition = ref.watch(
      passportProvider.select((passport) => passport.expeditionOf(widget.logId)),
    );
    if (log == null || trek == null || me == null || expedition == null || !expedition.isDone) {
      return _None(log: log, trek: trek);
    }
    // One certificate for a trek, whichever of its days it is opened from.
    final whole = expedition.asOne;
    final name = me.name.trim().isEmpty ? 'A trekker' : me.name.trim();
    return TrailPage(
      title: 'Certificate',
      lede: 'A keepsake to send or to print. It is not an official document.',
      bottom: SunButton(
        label: 'Share the picture',
        icon: Icons.ios_share_rounded,
        onPressed: () => _share(trek),
      ),
      children: [
        Semantics(
          image: true,
          label:
              'Certificate. $name finished ${trek.name}, '
              '${ref.altitude(whole.maxAltitudeM)}, ${Format.km(whole.distanceKm)} on foot, '
              'starting on ${Format.date(whole.startedAt)}.',
          child: GestureDetector(
            // For whoever has seen it drawn before.
            onTap: () => _drawing.value = 1,
            excludeFromSemantics: true,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: RepaintBoundary(
                  key: _picture,
                  child: _Certificate(
                    log: whole,
                    struckOn: expedition.stampedBy!.startedAt,
                    trek: trek,
                    name: name,
                    feet: ref.feet,
                    drawing: _drawing,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Certificate extends StatefulWidget {
  const _Certificate({
    required this.log,
    required this.struckOn,
    required this.trek,
    required this.name,
    required this.feet,
    required this.drawing,
  });

  final TrekLog log;
  final DateTime struckOn;
  final Trek trek;
  final String name;
  final bool feet;
  final Animation<double> drawing;

  @override
  State<_Certificate> createState() => _CertificateState();
}

class _CertificateState extends State<_Certificate> {
  late var _art = _make();

  CertificateArt _make() => CertificateArt(
    log: widget.log,
    struckOn: widget.struckOn,
    trek: widget.trek,
    name: widget.name,
    feet: widget.feet,
  );

  @override
  void didUpdateWidget(_Certificate old) {
    super.didUpdateWidget(old);
    if (old.log == widget.log &&
        old.struckOn == widget.struckOn &&
        old.trek == widget.trek &&
        old.name == widget.name &&
        old.feet == widget.feet) {
      return;
    }
    _art.dispose();
    _art = _make();
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: CertificateArt.box.aspectRatio,
    // A picture with see-through corners turns black in most chats.
    child: ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: CustomPaint(painter: _ArtPainter(_art, widget.drawing)),
    ),
  );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.drawing) : super(repaint: drawing);

  final CertificateArt art;
  final Animation<double> drawing;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / CertificateArt.box.width);
    art.paint(canvas, drawing.value);
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art;
}

/// Why there is no certificate, and where the walk is kept instead.
class _None extends StatelessWidget {
  const _None({required this.log, required this.trek});

  final TrekLog? log;
  final Trek? trek;

  @override
  Widget build(BuildContext context) {
    final name = trek?.name ?? 'this trek';
    return TrailPage(
      title: 'Certificate',
      children: [
        EmptyState(
          title: 'No certificate for this one',
          message: switch (log) {
            null => 'This walk is not in your journal.',
            TrekLog(simulated: true) =>
              'You played $name on the sofa. A certificate needs the real walk.',
            TrekLog(finished: false) =>
              'You turned back on $name. Your journal keeps what you walked.',
            _ when trek != null =>
              'This is a part of $name. The certificate comes once you have walked to '
                  '${trek!.high.name}.',
            _ => 'The trek is no longer listed. Your journal keeps what you walked.',
          },
          action: 'Open the journal',
          onAction: () => context.pushReplacement(Routes.journal),
        ),
      ],
    );
  }
}
