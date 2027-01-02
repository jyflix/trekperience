import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/ui/layout.dart';
import '../data/seed/people.dart' show isSampleNumber;
import '../domain/domain.dart';

/// Said beside a number that belongs to a made-up person, so that nobody counts
/// on it.
const sampleNumberNote = 'Sample person: this number cannot ring';

/// Everything that leaves the app: calls, maps, links and shares.
abstract final class Outside {
  /// Opens the dialler with [number] filled in. Never calls by itself, and says
  /// so instead when the number belongs to a made-up person.
  static Future<void> call(BuildContext context, String number) async {
    if (isSampleNumber(number)) return _cannotRing(context);
    return _open(
      context,
      Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^\d+]'), '')),
      'This device cannot make calls. The number is $number.',
    );
  }

  static Future<void> sms(BuildContext context, String number, String body) async {
    if (isSampleNumber(number)) return _cannotRing(context);
    return _open(
      context,
      smsLink(number, body),
      'This device cannot send messages.${number.isEmpty ? '' : ' The number is $number.'}',
    );
  }

  /// Opens a message to [number] with [body] typed in. iPhones only take the
  /// text after an ampersand. Apple promises none of it, so whatever matters
  /// must be there to copy as well.
  @visibleForTesting
  static Uri smsLink(String number, String body) => Uri.parse(
    'sms:${number.replaceAll(RegExp(r'[^\d+]'), '')}'
    '${defaultTargetPlatform == TargetPlatform.iOS ? '&' : '?'}body=${Uri.encodeComponent(body)}',
  );

  static void _cannotRing(BuildContext context) =>
      showToast(context, '$sampleNumberNote.', icon: Icons.phone_disabled_outlined);

  /// Opens a place in whichever maps app the phone uses.
  static Future<void> map(BuildContext context, double lat, double lng, [String? label]) => _open(
    context,
    Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$lat,$lng'}),
    '${label ?? 'The place'} is at ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}.',
  );

  /// Opens where [batch] meets. That is often a town, where the drive to the
  /// trailhead leaves, so the map looks it up by its name.
  static Future<void> meetingPlace(BuildContext context, Batch batch, Trek trek) =>
      meetsAtTrailhead(batch, trek)
      ? map(context, trek.base.lat, trek.base.lng, trek.base.name)
      : _open(
          context,
          Uri.https('www.google.com', '/maps/search/', {
            'api': '1',
            'query': '${batch.meetingPlace}, India',
          }),
          'You meet at ${batch.meetingPoint}.',
        );

  /// "Opens Rishikesh in your maps app."
  static String opensMeetingPlace(Batch batch, Trek trek) =>
      'Opens ${meetsAtTrailhead(batch, trek) ? _short(trek.base.name) : batch.meetingPlace} '
      'in your maps app.';

  static bool meetsAtTrailhead(Batch batch, Trek trek) =>
      batch.meetingPoint.contains(_short(trek.base.name));

  /// "Lohajung" for "Lohajung, 2,300 m".
  static String _short(String name) => name.split(RegExp(r'\s*[,(]')).first;

  static Future<void> web(BuildContext context, String url) =>
      _open(context, Uri.parse(url), 'Could not open $url');

  static Future<void> _open(BuildContext context, Uri uri, String fallback) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      opened = false;
    }
    if (!opened && context.mounted) showToast(context, fallback);
  }

  static Future<void> share(BuildContext context, String text, {String? subject}) => _share(
    context,
    () => ShareParams(text: text, subject: subject, sharePositionOrigin: _originOf(context)),
    orElse: 'Sharing is not available on this device.',
  );

  /// Shares what the `RepaintBoundary` behind [key] shows, as a picture. What is
  /// in there belongs into [AsPicture].
  static Future<void> sharePicture(
    BuildContext context,
    GlobalKey key, {
    required String name,
    String? text,
  }) => _share(context, () async {
    final origin = _originOf(context);
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: AsPicture.ratio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return ShareParams(
      files: [
        XFile.fromData(bytes!.buffer.asUint8List(), mimeType: 'image/png', name: '$name.png'),
      ],
      fileNameOverrides: ['$name.png'],
      text: text,
      sharePositionOrigin: origin,
    );
  }, orElse: 'Could not share the picture from here.');

  /// A picture takes a moment to draw and the phone's own sheet one to come up.
  /// A second tap in between would bring another sheet.
  static bool _isSharing = false;

  static Future<void> _share(
    BuildContext context,
    FutureOr<ShareParams> Function() make, {
    required String orElse,
  }) async {
    if (_isSharing) return;
    _isSharing = true;
    final at = GoRouter.maybeOf(context)?.state.uri;
    try {
      final params = await make();
      // They may have left meanwhile, or called for help.
      if (!context.mounted || GoRouter.maybeOf(context)?.state.uri != at) return;
      await SharePlus.instance
          .share(params)
          .timeout(
            // Not every phone says when its sheet is closed. It lies over the app by
            // now, so nobody can ask for a second one.
            const Duration(seconds: 2),
            onTimeout: () => ShareResult.unavailable,
          );
    } on Object {
      if (context.mounted) showToast(context, orElse);
    } finally {
      _isSharing = false;
    }
  }

  // iPads need to know where the share sheet should point.
  static Rect? _originOf(BuildContext context) {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }
}

/// Something that is sent as a picture. It looks the same from every phone: the
/// letters have their usual size, and landscapes are drawn as sharply as the
/// picture is taken, however coarse the screen.
class AsPicture extends StatelessWidget {
  const AsPicture({required this.child, super.key});

  /// Pixels to the point.
  static const ratio = 3.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.noScaling, devicePixelRatio: ratio),
    child: child,
  );
}
