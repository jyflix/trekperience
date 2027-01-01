import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/account_switcher.dart';
import 'package:trekperience/data/store/users.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  Widget door() => Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: TextButton(onPressed: () => showAccountSwitcher(context), child: const Text('Open')),
      ),
    ),
  );

  testWidgets('with large letters everybody has their full name and role', (tester) async {
    final app = await pumpScreen(tester, door(), size: const Size(320, 640), textScale: 1.6);
    await tester.tap(find.text('Open'));
    await letSettle(tester);
    for (final id in demoAccounts) {
      final user = app.read(userByIdProvider(id))!;
      final name = find.descendant(of: find.byType(StoneRow), matching: find.text(user.name));
      expect(name, findsOneWidget);
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: name, matching: find.byType(RichText)),
            )
            .didExceedMaxLines,
        isFalse,
      );
      expect(find.text(user.role.label), findsWidgets);
    }
    await tester.ensureVisible(find.text('Kabir Menon'));
    await letSettle(tester, 1);
    await tester.tap(find.text('Kabir Menon'));
    await letSettle(tester);
    expect(app.read(currentUserProvider)?.id, 'u-kabir');
  });

  testWidgets('with room for it they stand in a row', (tester) async {
    await pumpScreen(tester, door());
    await tester.tap(find.text('Open'));
    await letSettle(tester);
    expect(
      tester.getTopLeft(find.text('Ishaan')).dy,
      moreOrLessEquals(tester.getTopLeft(find.text('Kabir')).dy, epsilon: 1),
    );
  });
}
