import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/features/admin/admin_overview_screen.dart';
import 'package:trekperience/features/admin/approvals_screen.dart';
import 'package:trekperience/features/admin/audit_screen.dart';
import 'package:trekperience/features/admin/broadcast_screen.dart';
import 'package:trekperience/features/admin/controls_screen.dart';
import 'package:trekperience/features/admin/moderation_screen.dart';
import 'package:trekperience/features/admin/people_screen.dart';
import 'package:trekperience/features/admin/person_screen.dart';
import 'package:trekperience/features/admin/safety_desk_screen.dart';

import '../support/app.dart';

// Run with: flutter test test/shots/admin_shot.dart

const _admin = 'u-kabir';

/// Scrolls a page by [by] and waits for what comes into view.
Future<void> scrollOn(WidgetTester tester, double by) async {
  await tester.drag(find.byType(CustomScrollView).first, Offset(0, -by), warnIfMissed: false);
  await letSettle(tester);
}

void main() {
  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'day';
    testWidgets('overview $mode', (tester) async {
      await pumpScreen(
        tester,
        const AdminOverviewScreen(),
        as: _admin,
        tab: Routes.home,
        dark: dark,
      );
      await shoot(tester, 'admin_overview_$mode');
      for (var i = 1; i <= 3; i++) {
        await scrollOn(tester, 620);
        await shoot(tester, 'admin_overview_${mode}_$i');
      }
    });

    testWidgets('safety $mode', (tester) async {
      await pumpScreen(
        tester,
        const SafetyDeskScreen(),
        as: _admin,
        tab: Routes.safety,
        dark: dark,
      );
      await tester.pump(const Duration(milliseconds: 900));
      await shoot(tester, 'admin_safety_$mode');
      for (var i = 1; i <= 3; i++) {
        await scrollOn(tester, 620);
        await shoot(tester, 'admin_safety_${mode}_$i');
      }
    });

    testWidgets('people $mode', (tester) async {
      await pumpScreen(tester, const PeopleScreen(), as: _admin, tab: Routes.people, dark: dark);
      await shoot(tester, 'admin_people_$mode');
      await tester.tap(find.bySemanticsLabel(RegExp('^Trek leaders')));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 260));
      await shoot(tester, 'admin_people_${mode}_brush');
      await letSettle(tester);
      await shoot(tester, 'admin_people_${mode}_leaders');
      await tester.tap(find.bySemanticsLabel(RegExp('^Trek leaders')));
      await tester.showKeyboard(find.byType(TextField));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 240));
      await shoot(tester, 'admin_people_${mode}_closing');
      await tester.enterText(find.byType(TextField), 'pun');
      await letSettle(tester);
      await shoot(tester, 'admin_people_${mode}_typed');
      await tester.enterText(find.byType(TextField), 'nobody');
      await letSettle(tester);
      await shoot(tester, 'admin_people_${mode}_none');
    });

    testWidgets('person $mode', (tester) async {
      await pumpScreen(
        tester,
        const PersonScreen(userId: 'u-nikhil'),
        as: _admin,
        dark: dark,
      );
      await shoot(tester, 'admin_person_$mode');
      for (var i = 1; i <= 2; i++) {
        await scrollOn(tester, 620);
        await shoot(tester, 'admin_person_${mode}_$i');
      }
      await tester.tap(find.text('Change role'));
      await letSettle(tester);
      await shoot(tester, 'admin_person_${mode}_caps');
      await tester.tap(find.text('Leader'));
      await letSettle(tester);
      await shoot(tester, 'admin_person_${mode}_leader');
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await shoot(tester, 'admin_person_${mode}_painting');
      await letSettle(tester);
      await shoot(tester, 'admin_person_${mode}_painted');
      await tester.tap(find.text('Suspend'));
      await letSettle(tester);
      await shoot(tester, 'admin_person_${mode}_why');
      await tester.tap(find.text('A false SOS'));
      await letSettle(tester);
      await tester.tap(find.text('Suspend Nikhil'));
      await letSettle(tester, 6);
      await shoot(tester, 'admin_person_${mode}_paused');
    });

    testWidgets('moderation $mode', (tester) async {
      await pumpScreen(tester, const ModerationScreen(), as: _admin, dark: dark);
      await shoot(tester, 'admin_moderation_$mode');
      await tester.tap(find.text('Take it down').first);
      await letSettle(tester);
      await tester.tap(find.textContaining('or a scam'));
      await letSettle(tester);
      await shoot(tester, 'admin_moderation_${mode}_why');
      await tester.tap(find.text('Take it down').last);
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        if (i == 2 || i == 4 || i == 6 || i == 8) {
          await shoot(tester, 'admin_moderation_${mode}_fold_$i');
        }
      }
      await letSettle(tester);
      await shoot(tester, 'admin_moderation_${mode}_next');
      await tester.tap(find.text('Keep it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 170));
      await shoot(tester, 'admin_moderation_${mode}_drop');
      await tester.pump(const Duration(milliseconds: 110));
      await shoot(tester, 'admin_moderation_${mode}_drop_2');
      await letSettle(tester, 6);
      await shoot(tester, 'admin_moderation_${mode}_clear');
      await tester.tap(find.textContaining('Taken down, '));
      await letSettle(tester);
      await shoot(tester, 'admin_moderation_${mode}_down');
    });

    testWidgets('broadcast $mode', (tester) async {
      await pumpScreen(tester, const BroadcastScreen(), as: _admin, dark: dark);
      await shoot(tester, 'admin_broadcast_$mode');
      await tester.tap(find.bySemanticsLabel(RegExp('^Trek leaders')));
      await tester.tap(find.bySemanticsLabel(RegExp('^Members')));
      await scrollOn(tester, 500);
      await shoot(tester, 'admin_broadcast_${mode}_1');
      await tester.tap(find.text('Avalanche'));
      await letSettle(tester);
      await shoot(tester, 'admin_broadcast_${mode}_look');
      await scrollOn(tester, 900);
      await shoot(tester, 'admin_broadcast_${mode}_end');
      await tester.tap(find.textContaining('Send to'));
      await tester.pump();
      for (var i = 0; i < 46; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        if (const {12, 19, 24, 30, 38}.contains(i)) {
          await shoot(tester, 'admin_broadcast_${mode}_run_$i');
        }
      }
      await letSettle(tester);
      await shoot(tester, 'admin_broadcast_${mode}_up');
      await tester.tap(find.text('Withdraw').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      await shoot(tester, 'admin_broadcast_${mode}_fold');
      await letSettle(tester);
      await tester.tap(find.text('Withdraw').first);
      await letSettle(tester, 6);
      await shoot(tester, 'admin_broadcast_${mode}_none');
    });

    testWidgets('controls $mode', (tester) async {
      await pumpScreen(tester, const ControlsScreen(), as: _admin, dark: dark);
      await shoot(tester, 'admin_controls_$mode');
      await tester.tap(find.byType(Switch).first);
      await letSettle(tester);
      await shoot(tester, 'admin_controls_${mode}_sure');
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        if (i == 5 || i == 7) await shoot(tester, 'admin_controls_${mode}_swing_$i');
      }
      await letSettle(tester);
      await scrollOn(tester, 500);
      await tester.tap(find.byType(Switch).last);
      await letSettle(tester);
      await shoot(tester, 'admin_controls_${mode}_drill');
      await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
      await letSettle(tester, 4);
      await shoot(tester, 'admin_controls_${mode}_drilling');
      await scrollOn(tester, -900);
      await shoot(tester, 'admin_controls_${mode}_changed');
      await tester.tap(find.text('Treks'));
      await letSettle(tester);
      await shoot(tester, 'admin_controls_${mode}_treks');
      await tester.tap(find.byType(Switch).at(3));
      await letSettle(tester);
      await shoot(tester, 'admin_controls_${mode}_pause');
      await tester.tap(find.text('Pause it'));
      await letSettle(tester);
      await shoot(tester, 'admin_controls_${mode}_paused');
    });

    testWidgets('audit $mode', (tester) async {
      await pumpScreen(tester, const AuditScreen(), as: _admin, dark: dark);
      await shoot(tester, 'admin_audit_$mode');
      await tester.enterText(find.byType(TextField), 'stanzin charge');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 270));
      await shoot(tester, 'admin_audit_${mode}_marking');
      await letSettle(tester);
      await shoot(tester, 'admin_audit_${mode}_marked');
      await tester.enterText(find.byType(TextField), 'nothing like it');
      await letSettle(tester);
      await shoot(tester, 'admin_audit_${mode}_none');
      await tester.tap(find.text('Show everything'));
      await letSettle(tester);
      await tester.tap(find.text('Anyone'));
      await letSettle(tester);
      await shoot(tester, 'admin_audit_${mode}_who');
      await tester.tap(find.text('Meera Negi').last);
      await letSettle(tester);
      await shoot(tester, 'admin_audit_${mode}_meera');
    });

    testWidgets('approvals $mode', (tester) async {
      await pumpScreen(
        tester,
        const ApprovalsScreen(),
        as: _admin,
        tab: Routes.approvals,
        dark: dark,
      );
      await shoot(tester, 'admin_approvals_$mode');
      final paper = find.byType(ListView).last;
      await tester.drag(paper, const Offset(0, -420));
      await letSettle(tester);
      await shoot(tester, 'admin_approvals_${mode}_down');
      // Halfway through a drag to the right.
      final hand = await tester.startGesture(tester.getCenter(paper));
      for (var i = 0; i < 12; i++) {
        await hand.moveBy(const Offset(13, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'admin_approvals_${mode}_drag');
      await hand.up();
      await letSettle(tester);
      await shoot(tester, 'admin_approvals_${mode}_sure');
      await tester.tap(find.text('Make them a trek leader'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (i == 2 || i == 4 || i == 8) await shoot(tester, 'admin_approvals_${mode}_stamp_$i');
      }
      await tester.pump(const Duration(milliseconds: 250));
      await shoot(tester, 'admin_approvals_${mode}_leaving');
      await letSettle(tester);
      await shoot(tester, 'admin_approvals_${mode}_listing');
      for (var i = 1; i <= 4; i++) {
        await tester.drag(paper, const Offset(0, -430));
        await letSettle(tester);
        await shoot(tester, 'admin_approvals_${mode}_listing_$i');
      }
      await tester.tap(find.text('Refuse'));
      await letSettle(tester);
      await shoot(tester, 'admin_approvals_${mode}_why');
      await tester.tap(find.textContaining('where the facts come from'));
      await letSettle(tester);
      await tester.tap(find.textContaining('Refuse and tell'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shoot(tester, 'admin_approvals_${mode}_refused');
      await letSettle(tester);
      await tester.tap(find.text('Decided'));
      await letSettle(tester);
      await shoot(tester, 'admin_approvals_${mode}_decided');
    });
  }

  testWidgets('other people', (tester) async {
    for (final id in [
      'u-kabir',
      'u-stanzin',
      'u-yash',
      'u-meera',
      'u-pankaj',
      'u-ishaan',
      'u-none',
    ]) {
      await pumpScreen(tester, PersonScreen(userId: id), as: _admin);
      await shoot(tester, 'admin_person_${id.substring(2)}');
      await scrollOn(tester, 500);
      await shoot(tester, 'admin_person_${id.substring(2)}_1');
    }
  });

  testWidgets('quiet desk', (tester) async {
    await pumpScreen(
      tester,
      const SafetyDeskScreen(),
      as: _admin,
      tab: Routes.safety,
      overrides: [
        visibleIncidentsProvider.overrideWith(
          (ref) => [
            for (final incident in ref.watch(incidentsProvider))
              if (!incident.isOpen) incident,
          ],
        ),
      ],
    );
    await tester.pump(const Duration(milliseconds: 900));
    await shoot(tester, 'admin_safety_quiet');
  });

  // The smallest phone with the largest text, from top to bottom.
  for (final (name, screen, tab) in <(String, Widget, String?)>[
    ('overview', const AdminOverviewScreen(), Routes.home),
    ('safety', const SafetyDeskScreen(), Routes.safety),
    ('people', const PeopleScreen(), Routes.people),
    ('person', const PersonScreen(userId: 'u-stanzin'), null),
    ('moderation', const ModerationScreen(), null),
    ('broadcast', const BroadcastScreen(), null),
    ('controls', const ControlsScreen(), null),
    ('audit', const AuditScreen(), null),
  ]) {
    testWidgets('tiny $name', (tester) async {
      await pumpScreen(
        tester,
        screen,
        as: _admin,
        tab: tab,
        size: const Size(320, 640),
        textScale: 1.6,
        still: true,
      );
      await shoot(tester, 'admin_tiny_$name');
      for (var i = 1; i <= 5; i++) {
        await scrollOn(tester, 430);
        await shoot(tester, 'admin_tiny_${name}_$i');
      }
    });
  }

  testWidgets('small approvals', (tester) async {
    await pumpScreen(
      tester,
      const ApprovalsScreen(),
      as: _admin,
      tab: Routes.approvals,
      size: const Size(320, 640),
      textScale: 1.6,
    );
    await shoot(tester, 'admin_small_approvals');
    await tester.drag(find.byType(ListView).last, const Offset(0, -260));
    await letSettle(tester);
    await shoot(tester, 'admin_small_approvals_1');
    await tester.tap(find.text('Approve'));
    await letSettle(tester);
    await shoot(tester, 'admin_small_approvals_2');
    await tester.tapAt(const Offset(160, 20));
    await letSettle(tester);
    await tester.tap(find.text('Refuse'));
    await letSettle(tester);
    await shoot(tester, 'admin_small_approvals_3');
  });
}
