import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/access_look.dart';
import 'package:trekperience/common/access_note.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/booking/access_note.dart' as booking;
import 'package:trekperience/features/community/access.dart';
import 'package:trekperience/features/leader/today_ahead.dart';
import 'package:trekperience/features/prepare/permit_rows.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  final trek = catalogTreks.firstWhere((trek) => trek.id == 'brahmatal');

  test('a trail under an avalanche alert says so, and not only that it needs a permit', () {
    expect(accessLook(trek, month: 1), (
      tone: Tone.warn,
      icon: Icons.warning_amber_rounded,
      words: 'Avalanche danger',
    ));
    expect(accessLook(trek, month: 10).words, Access.permitOnly.label);
  });

  testWidgets('no folded note cuts a warning off', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(
          children: [
            AccessNote(trek),
            booking.AccessNote(trek),
            AccessTag(trek.id, note: true),
            AccessLines(trek),
            LongNote(trek.accessNote),
          ],
        ),
      ),
      size: const Size(320, 2400),
    );
    final notes = tester.widgetList<Text>(find.textContaining('Ask at the Lohajung check post'));
    expect(notes, hasLength(5));
    for (final note in notes) {
      expect(note.maxLines, isNull);
      expect(note.data, endsWith('ran to the evening of 30 December 2026.'));
    }
    final more = find.text('Read all of it');
    expect(more, findsNWidgets(5));
    for (var i = 0; i < 5; i++) {
      await tester.tap(more.first);
      await letSettle(tester, 1);
    }
    expect(find.textContaining('more than 200 trekkers set out'), findsNWidgets(5));
  });
}
