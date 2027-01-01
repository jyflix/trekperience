import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/reminder_row.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/store/settings.dart';

import '../support/app.dart';
import '../support/reminders.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('the switch shows what the phone allows, looked up again on coming back', (
    tester,
  ) async {
    final board = PaperBoard();
    final app = await pumpScreen(
      tester,
      const Scaffold(body: Center(child: ReminderRow())),
      overrides: [reminderBoardProvider.overrideWithValue(board)],
    );
    bool isOn() => tester.widget<Switch>(find.byType(Switch)).value;
    Future<void> comeBack() async {
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await letSettle(tester, 1);
    }

    await tester.tap(find.byType(Switch));
    await letSettle(tester, 1);
    expect(isOn(), isTrue);

    board.allowed = false;
    await comeBack();
    expect(isOn(), isFalse);
    expect(find.textContaining('Blocked in the phone’s settings'), findsOneWidget);
    expect(find.textContaining('Works without internet'), findsNothing);
    await tester.tap(find.text('Remind me of trips'));
    await tester.pump();
    expect(board.settingsOpened, 1);

    // What was asked for is still wanted once the phone allows it again.
    board.allowed = true;
    await comeBack();
    expect(isOn(), isTrue);
    expect(app.read(settingsProvider).reminders, isTrue);
  });
}
