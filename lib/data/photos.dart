import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path_provider/path_provider.dart';

/// Where the app keeps its own copies of the photos people pick: a folder for
/// each kind, below the app's documents. The system may throw away what the
/// picker hands over at any time.
enum PhotoShelf {
  journal,
  campfire;

  /// An iPhone moves the folder with every update of the app, so look a photo
  /// up here by [photoName] when its saved path has gone stale.
  Future<String> home() async => '${(await getApplicationDocumentsDirectory()).path}/$name';

  /// Copies [photo] here and returns where it is now.
  Future<String> keep(XFile photo) async {
    if (kIsWeb) return photo.path;
    final folder = await Directory(await home()).create(recursive: true);
    final path = '${folder.path}/${photoName(photo.path)}';
    await photo.saveTo(path);
    return path;
  }

  /// Deletes every copy on every shelf. The phone's own gallery is not touched.
  static Future<void> clearAll() async {
    if (kIsWeb) return;
    for (final shelf in values) {
      try {
        final folder = Directory(await shelf.home());
        if (await folder.exists()) await folder.delete(recursive: true);
      } on Object catch (error) {
        // What cannot be deleted must not stop the demo from starting over.
        debugPrint('Photos of the ${shelf.name}: $error');
      }
    }
  }
}

String photoName(String path) => path.split(RegExp(r'[/\\]')).last;
