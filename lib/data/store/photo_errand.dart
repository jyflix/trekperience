import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/json.dart';
import '../photos.dart';
import 'persisted_notifier.dart';

/// What somebody was in the middle of when they left for the camera or the
/// gallery.
///
/// Android often ends an app while the camera stands in front of it, to have
/// the memory. This is written down before, so that the next start can take
/// them back to where they were.
@immutable
class PhotoErrand {
  const PhotoErrand({required this.userId, this.logId, this.draft, this.photo});

  PhotoErrand.fromJson(Json j)
    : this(
        userId: j.text('userId'),
        logId: j.textOrNull('logId'),
        draft: j.object('draft'),
        photo: j.textOrNull('photo'),
      );

  final String userId;

  /// The journal entry the photos are for. Null when it is a post.
  final String? logId;

  /// The unfinished post, in the words of the page that writes it.
  final Json? draft;

  /// The photo the post was waiting for, once it has been found.
  final String? photo;

  Json toJson() => {'userId': userId, 'logId': logId, 'draft': draft, 'photo': photo};
}

final photoErrandProvider = NotifierProvider<PhotoErrandNotifier, PhotoErrand?>(
  PhotoErrandNotifier.new,
);

class PhotoErrandNotifier extends PersistedNotifier<PhotoErrand?> {
  @override
  String storeKey() => 'photo-errand';

  @override
  PhotoErrand? seed() => null;

  @override
  PhotoErrand? decode(Object json) => PhotoErrand.fromJson(json as Json);

  @override
  Object? encode(PhotoErrand? value) => value?.toJson();

  /// Right before the camera or the gallery opens.
  void leave({String? logId, Json? draft}) =>
      state = PhotoErrand(userId: me.id, logId: logId, draft: draft);

  /// Back again, and nothing has to be remembered any more.
  void done() {
    if (state != null) state = null;
  }

  /// The [photo] of the post has turned up after a restart.
  void found(String photo) {
    final errand = state;
    if (errand == null) return;
    state = PhotoErrand(userId: errand.userId, draft: errand.draft, photo: photo);
  }
}

/// Fetches what the camera or the gallery had to hand over after the app was
/// already gone, and keeps it on a shelf. Replaced in tests, which have neither.
final lostPhotosProvider = Provider<Future<List<String>> Function(PhotoShelf shelf)>(
  (ref) => _lostPhotos,
);

Future<List<String>> _lostPhotos(PhotoShelf shelf) async {
  // Nothing of the kind happens elsewhere, and the plugin does not answer there.
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const [];
  try {
    final lost = await ImagePicker().retrieveLostData();
    return [for (final photo in lost.files ?? const <XFile>[]) await shelf.keep(photo)];
  } on Object catch (error) {
    debugPrint('Lost photos: $error');
    return const [];
  }
}
