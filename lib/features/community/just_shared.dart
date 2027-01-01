import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The post that has just been let go of in the composer and is on its way to
/// the fire. The campfire takes it from here when the spark lands.
final justSharedProvider = NotifierProvider<JustShared, String?>(JustShared.new);

class JustShared extends Notifier<String?> {
  @override
  String? build() => null;

  void send(String postId) => state = postId;

  void landed() => state = null;
}
