import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  group('the beginning of a long access note', () {
    test('ends where a sentence ends', () {
      for (final trek in catalogTreks) {
        final (:lead, :rest) = splitNote(trek.accessNote);
        expect(lead, endsWith('.'), reason: trek.id);
        expect('$lead $rest'.trim().length, trek.accessNote.trim().length, reason: trek.id);
      }
    });

    test('names an avalanche wherever the note has it', () {
      for (final trek in catalogTreks) {
        if (!avalancheAlert(trek, 1)) continue;
        expect(splitNote(trek.accessNote).lead.toLowerCase(), contains('avalanche'));
      }
      const buried =
          'A permit is needed, and it is given out at the check post in the last village before the '
          'trail. Bring a copy of your ID. An avalanche alert runs until Sunday. Dogs stay at home.';
      expect(splitNote(buried), (
        lead:
            'A permit is needed, and it is given out at the check post in the last village before '
            'the trail. An avalanche alert runs until Sunday.',
        rest: 'Bring a copy of your ID. Dogs stay at home.',
      ));
    });

    test('says at Brahmatal whom to ask, and until when the alert ran', () {
      final trek = catalogTreks.firstWhere((trek) => trek.id == 'brahmatal');
      expect(
        splitNote(trek.accessNote).lead,
        allOf(contains('Lohajung check post'), contains('30 December 2026')),
      );
    });
  });

  test('avalanches come down from December to March', () {
    final trek = catalogTreks.firstWhere((trek) => trek.id == 'brahmatal');
    expect(
      [
        for (var month = 1; month <= 12; month++)
          if (avalancheAlert(trek, month)) month,
      ],
      [1, 2, 3, 12],
    );
    expect(avalancheAlert(catalogTreks.firstWhere((trek) => trek.id == 'rajmachi'), 1), isFalse);
  });
}
