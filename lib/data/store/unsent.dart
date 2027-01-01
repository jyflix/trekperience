import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session.dart';

final unsentProvider = NotifierProvider<Unsent, Map<String, String>>(Unsent.new);

/// Words somebody has typed and not sent, by where they typed them: in the room
/// of a batch, say, or under a post. They wait here until they are sent, so
/// that looking something up in between costs nothing. Another account does
/// not find them, and they go with the app.
class Unsent extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    ref.watch(sessionProvider.select((session) => session.userId));
    return const {};
  }

  /// What waits at [place], such as `room/b-7`. Empty when nothing does.
  String at(String place) => state[place] ?? '';

  /// Remembers [words] for [place]. Call it with every change, and with nothing
  /// once they are sent.
  void keep(String place, String words) {
    if (words.trim().isEmpty) {
      if (state.containsKey(place)) state = {...state}..remove(place);
    } else {
      state = {...state, place: words};
    }
  }
}
