import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/briefing_screen.dart';
import 'package:trekperience/features/leader/incident_screen.dart';
import 'package:trekperience/features/leader/leader_incidents_screen.dart';

import '../support/app.dart';

const _stanzin = 'u-stanzin', _kabir = 'u-kabir', _small = Size(320, 640);

Future<void> _scroll(WidgetTester tester, double by) async {
  await tester.drag(find.byType(CustomScrollView).first, Offset(0, -by));
  await letSettle(tester, 2);
}

/// The top of a page and what follows, a screen at a time.
Future<void> _pages(WidgetTester tester, String name, int count, {double by = 560}) async {
  for (var i = 0; i < count; i++) {
    if (i > 0) await _scroll(tester, by);
    await shoot(tester, '${name}_$i');
  }
}

/// Opens [screen] on top of another page, so that it has its back button.
Future<void> _open(WidgetTester tester, Widget screen) async {
  final under = tester.element(find.byKey(const ValueKey('under')));
  Navigator.of(under).push(MaterialPageRoute<void>(builder: (_) => screen)).ignore();
  await letSettle(tester, 3);
}

const _under = Scaffold(key: ValueKey('under'));

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> incident(
    WidgetTester tester,
    String id, {
    String? as = _stanzin,
    bool dark = false,
    DateTime? now,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool still = false,
  }) async {
    final read = await pumpScreen(
      tester,
      _under,
      as: as,
      dark: dark,
      now: now,
      size: size,
      textScale: textScale,
      still: still,
    );
    await _open(tester, IncidentScreen(incidentId: id));
    return read;
  }

  testWidgets('incident', (tester) async {
    await incident(tester, 'in-batch');
    await _pages(tester, 'leader_incident', 4);
  });

  testWidgets('incident moves', (tester) async {
    final read = await incident(tester, 'in-sos', as: _kabir);
    await shoot(tester, 'leader_move_raised');
    final store = read.read(incidentsProvider.notifier);
    await tester.tap(find.text('I have seen it'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await shoot(tester, 'leader_move_seen');
    await letSettle(tester, 4);
    await tester.tap(find.text('Help is on the way').last);
    await letSettle(tester);
    await shoot(tester, 'leader_move_sheet');
    Navigator.of(tester.element(find.text('What help is coming?'))).pop();
    await letSettle(tester);
    store.advance('in-sos', IncidentStatus.responding, 'Two of us are on the way.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await shoot(tester, 'leader_move_responding');
    await letSettle(tester, 3);
    store.advance('in-sos', IncidentStatus.resolved, 'Found, cold but fine.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await shoot(tester, 'leader_move_closing');
    await letSettle(tester, 3);
    await shoot(tester, 'leader_move_closed');
  });

  testWidgets('incident dark', (tester) async {
    await incident(tester, 'in-sos', as: _kabir, dark: true, now: DateTime(2027, 1, 9, 19, 10));
    await _pages(tester, 'leader_incident_dark', 3);
  });

  testWidgets('incident drill', (tester) async {
    final read = await pumpScreen(tester, _under, as: _kabir);
    read.read(flagsProvider.notifier).set(const AppFlags(sosDrill: true));
    final drill = read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.lost, trekId: 'brahmatal');
    await _open(tester, IncidentScreen(incidentId: drill.id));
    await shoot(tester, 'leader_incident_drill');
  });

  testWidgets('incident caller', (tester) async {
    await incident(tester, 'in-sos', as: 'u-yash');
    await _pages(tester, 'leader_incident_caller', 2);
  });

  testWidgets('incident small', (tester) async {
    await incident(tester, 'in-batch', size: _small, textScale: 1.6, still: true);
    await _pages(tester, 'leader_incident_small', 7, by: 420);
  });

  Future<ProviderContainer> list(
    WidgetTester tester, {
    String as = _stanzin,
    bool dark = false,
    DateTime? now,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool still = false,
  }) => pumpScreen(
    tester,
    const LeaderIncidentsScreen(),
    as: as,
    dark: dark,
    now: now,
    size: size,
    textScale: textScale,
    still: still,
    tab: Routes.incidents,
  );

  testWidgets('list', (tester) async {
    final read = await list(tester);
    await _pages(tester, 'leader_list', 2);
    await _scroll(tester, -900);
    final batch = read.read(incidentByIdProvider('in-batch'))!.batchId;
    read
        .read(incidentsProvider.notifier)
        .raise(kind: IncidentKind.injury, batchId: batch, altitudeM: 3050, note: 'Ankle.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 620));
    await shoot(tester, 'leader_list_new');
    await letSettle(tester);
    await shoot(tester, 'leader_list_two');
  });

  testWidgets('list dark', (tester) async {
    await list(tester, dark: true, now: DateTime(2027, 1, 9, 18, 50));
    await _pages(tester, 'leader_list_dark', 1);
  });

  testWidgets('list quiet', (tester) async {
    final read = await list(tester);
    read.read(incidentsProvider.notifier).advance('in-batch', IncidentStatus.resolved);
    await letSettle(tester);
    await shoot(tester, 'leader_list_quiet');
  });

  testWidgets('list home', (tester) async {
    await list(tester, as: 'u-pema');
    await shoot(tester, 'leader_list_home');
  });

  testWidgets('list small', (tester) async {
    await list(tester, size: _small, textScale: 1.6, still: true);
    await _pages(tester, 'leader_list_small', 3, by: 420);
  });

  Future<ProviderContainer> briefing(
    WidgetTester tester, {
    DateTime? now,
    bool dark = false,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool still = false,
  }) async {
    final read = await pumpScreen(
      tester,
      _under,
      as: _stanzin,
      now: now ?? DateTime(2027, 1, 9, 17, 10),
      dark: dark,
      size: size,
      textScale: textScale,
      still: still,
    );
    await _open(tester, BriefingScreen(batchId: read.read(onTrailBatchProvider)!.id));
    return read;
  }

  testWidgets('briefing', (tester) async {
    await briefing(tester);
    await _pages(tester, 'leader_brief', 3, by: 520);
    await tester.tap(find.text('Pin it in the room'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 280));
    await shoot(tester, 'leader_brief_pinning');
    await letSettle(tester);
    await shoot(tester, 'leader_brief_pinned');
  });

  testWidgets('briefing turning', (tester) async {
    await briefing(tester);
    final wheel = tester.getCenter(find.text('We walk at')).translate(0, 130);
    final finger = await tester.startGesture(wheel);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(13, 0));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await shoot(tester, 'leader_brief_turning');
    await finger.up();
    await letSettle(tester);
    await shoot(tester, 'leader_brief_early');
    await tester.tap(find.text('Turn round'));
    await tester.pump(const Duration(milliseconds: 150));
    await shoot(tester, 'leader_brief_hand');
    await letSettle(tester);
    await shoot(tester, 'leader_brief_turn');
    await _scroll(tester, 1500);
    await tester.tap(find.text('Change the wording'));
    await letSettle(tester);
    await shoot(tester, 'leader_brief_own');
  });

  testWidgets('briefing dark', (tester) async {
    await briefing(tester, dark: true);
    await _pages(tester, 'leader_brief_dark', 2);
  });

  testWidgets('briefing small', (tester) async {
    await briefing(tester, size: _small, textScale: 1.6, still: true);
    await _pages(tester, 'leader_brief_small', 7, by: 400);
  });
}
