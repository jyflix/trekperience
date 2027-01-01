import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';

/// What came of asking for a photo.
sealed class PhotoAnswer {
  const PhotoAnswer();
}

class PhotoPicked extends PhotoAnswer {
  const PhotoPicked(this.path);

  final String path;
}

/// They changed their mind, which needs no comment.
class PhotoNone extends PhotoAnswer {
  const PhotoNone();
}

/// The phone has been told not to let this app near its camera or photos.
class PhotoRefused extends PhotoAnswer {
  const PhotoRefused({required this.camera});

  final bool camera;
}

class PhotoFailed extends PhotoAnswer {
  const PhotoFailed();
}

/// Where photos come from. Replaced in tests, which have no gallery.
abstract interface class PhotoSource {
  Future<PhotoAnswer> take({required bool camera});

  /// Throws away the copy that [take] made.
  Future<void> forget(String path);
}

final photoSourceProvider = Provider<PhotoSource>((ref) => const PhonePhotos());

class PhonePhotos implements PhotoSource {
  const PhonePhotos();

  @override
  Future<PhotoAnswer> take({required bool camera}) async {
    try {
      final photo = await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        // Sharp on any phone, and a tenth of what the camera made.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 86,
        requestFullMetadata: false,
      );
      if (photo == null) return const PhotoNone();
      return PhotoPicked(await _keep(photo));
    } on PlatformException catch (trouble) {
      return trouble.code.contains('access_denied')
          ? PhotoRefused(camera: camera)
          : const PhotoFailed();
    } on Object {
      return const PhotoFailed();
    }
  }

  @override
  Future<void> forget(String path) async {
    if (kIsWeb) return;
    try {
      // By name, because the folder may have moved since.
      await File('${await _home()}/${_nameOf(path)}').delete();
    } on Object {
      // Gone already, which is what was asked for.
    }
  }

  /// The picker hands over a file the system may throw away at any time, so it
  /// moves somewhere permanent.
  static Future<String> _keep(XFile photo) async {
    if (kIsWeb) return photo.path;
    final home = Directory(await _home());
    await home.create(recursive: true);
    final path = '${home.path}/${_nameOf(photo.path)}';
    await photo.saveTo(path);
    return path;
  }
}

Future<String> _home() async => '${(await getApplicationDocumentsDirectory()).path}/campfire';

String _nameOf(String path) => path.split(RegExp(r'[/\\]')).last;

/// Where this phone keeps the photos today. On an iPhone the folder gets a new
/// address with every update of the app, so a saved path goes stale.
final _photoHomeProvider = FutureProvider<String?>((ref) async {
  if (kIsWeb) return null;
  try {
    return await _home();
  } on Object {
    return null;
  }
}, retry: (_, _) => null);

/// A photo on this phone. Someone may have deleted it since.
class PhotoFile extends ConsumerWidget {
  const PhotoFile(this.path, {super.key});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(_photoHomeProvider).value;
    return Semantics(
      image: true,
      label: 'Photo',
      child: LayoutBuilder(
        builder: (context, box) => Image(
          image: ResizeImage.resizeIfNeeded(
            box.hasBoundedWidth
                ? (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round()
                : null,
            null,
            // A browser hands out addresses instead of files.
            kIsWeb ? NetworkImage(path) : FileImage(_found(home)),
          ),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, _, _) => ColoredBox(
            color: context.palette.sunken,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'This photo is no longer on the phone.',
                  textAlign: TextAlign.center,
                  style: Type.small.soft(context),
                ),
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
