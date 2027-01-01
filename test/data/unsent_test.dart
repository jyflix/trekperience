import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/unsent.dart';

import 'phone.dart';

void main() {
  test('what was typed waits where it was typed', () {
    final phone = Phone()..as('u-ananya');
    final unsent = phone.read(unsentProvider.notifier)
      ..keep('room/b-1', 'Is there a')
      ..keep('post/p-1', 'Lovely');
    expect(unsent.at('room/b-1'), 'Is there a');
    expect(unsent.at('post/p-1'), 'Lovely');
    expect(unsent.at('room/b-2'), isEmpty);

    // Sent, or wiped away.
    unsent.keep('room/b-1', '  ');
    expect(unsent.at('room/b-1'), isEmpty);
    expect(unsent.at('post/p-1'), 'Lovely');
  });

  test('nobody finds the words of the account before', () {
    final phone = Phone()..as('u-ananya');
    phone.read(unsentProvider.notifier).keep('room/b-1', 'My doctor said');
    phone.as('u-stanzin');
    expect(phone.read(unsentProvider.notifier).at('room/b-1'), isEmpty);
    expect(phone.read(unsentProvider), isEmpty);
  });
}
