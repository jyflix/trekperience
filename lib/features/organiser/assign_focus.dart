import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/session.dart';

/// The batch to put first when the leaders screen opens. Set by whoever sends
/// the organiser there, and dropped once the screen has used it.
final assignFocusProvider = NotifierProvider<AssignFocus, String?>(AssignFocus.new);

class AssignFocus extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(sessionProvider.select((session) => session.userId));
    return null;
  }

  void show(String? batchId) => state = batchId;
}
