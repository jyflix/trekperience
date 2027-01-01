import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/ui/word_cache.dart';

void main() {
  test('a word goes when many others have been asked for since, and not before', () {
    const style = TextStyle(fontSize: 12);
    final words = WordCache();
    addTearDown(words.dispose);
    final first = words.of('first', style), second = words.of('second', style);
    expect(words.of('first', style), same(first));

    for (var i = 2; i < WordCache.room; i++) {
      words.of('$i', style);
    }
    expect([first.debugDisposed, second.debugDisposed], [false, false]);
    words.of('one too many', style);
    expect(second.debugDisposed, isTrue, reason: 'nobody has asked for it the longest');
    expect(first.debugDisposed, isFalse);
    expect(first.width, greaterThan(0));
  });
}
