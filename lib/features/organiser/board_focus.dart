import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/store/session.dart';

/// A day the season board should travel to the next time it is in sight, such
/// as the start of a batch that has just been opened.
final boardFocusProvider = NotifierProvider<BoardFocus, DateTime?>(BoardFocus.new);

class BoardFocus extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    ref.watch(sessionProvider.select((session) => session.userId));
    return null;
  }

  void show(DateTime? day) => state = day;
}
