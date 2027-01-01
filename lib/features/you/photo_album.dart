import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../data/store/journal.dart';

/// Where the journal's photos come from. Tests have no gallery and put their
/// own album here.
final photoAlbumProvider = Provider<PhotoAlbum>((ref) => const PhotoAlbum());

class PhotoAlbum {
  const PhotoAlbum();

  /// Lets them choose from the phone's gallery and keeps a copy of each. Empty
  /// when they changed their mind, null when the gallery would not open.
  Future<List<String>?> choose() async {
    try {
      final chosen = await ImagePicker().pickMultiImage(
        // Sharp on any phone, and a tenth of what the camera made.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 86,
        requestFullMetadata: false,
      );
      return [for (final photo in chosen) await _keep(photo)];
    } on Object {
      return null;
    }
  }

  /// The system may throw away what the picker hands over at any time, so it
  /// moves somewhere permanent.
  static Future<String> _keep(XFile photo) async {
    if (kIsWeb) return photo.path;
    final home = await Directory(await _home()).create(recursive: true);
    final path = '${home.path}/${_nameOf(photo.path)}';
    await photo.saveTo(path);
    return path;
  }
}

Future<String> _home() async => '${(await getApplicationDocumentsDirectory()).path}/journal';

String _nameOf(String path) => path.split(RegExp(r'[/\\]')).last;

/// Where this phone keeps the photos today: an iPhone moves the folder with
/// every update of the app, so a saved path goes stale.
///
/// Looked up once each time the app runs, and that is also the moment to clear
/// away photos that no entry holds any more. Not sooner: until then a removed
/// one can still come back with Undo.
final _photoHomeProvider = FutureProvider<String?>((ref) async {
  if (kIsWeb) return null;
  final held = {
    for (final log in ref.read(journalProvider))
      for (final photo in log.photos) _nameOf(photo),
  };
  try {
    final home = await _home();
    final folder = Directory(home);
    if (folder.existsSync()) {
      await for (final file in folder.list()) {
        if (file is File && !held.contains(_nameOf(file.path))) await file.delete();
      }
    }
    return home;
  } on Object {
    return null;
  }
}, retry: (_, _) => null);

/// A photo from the journal. Someone may have cleared the phone since.
class JournalPhoto extends ConsumerWidget {
  const JournalPhoto(this.path, {this.fit = BoxFit.cover, super.key});

  final String path;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(_photoHomeProvider).value;
    return LayoutBuilder(
      builder: (context, box) => Image(
        image: ResizeImage.resizeIfNeeded(
          box.hasBoundedWidth
              ? (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round()
              : null,
          null,
          // A browser hands out addresses instead of files.
          kIsWeb ? NetworkImage(path) : FileImage(_found(home)),
        ),
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (context, _, _) => ColoredBox(
          color: context.palette.sunken,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'No longer on this phone',
                textAlign: TextAlign.center,
                style: Type.small.soft(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  File _found(String? home) {
    final file = File(path);
    return home == null || file.existsSync() ? file : File('$home/${_nameOf(path)}');
  }
}
