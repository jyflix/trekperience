import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/who_sees_health.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/roster.dart';
import 'package:trekperience/features/intro/trail_ready_screen.dart';
import 'package:trekperience/features/you/edit_profile_screen.dart';

import '../data/phone.dart';
import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  test('who reads the health notes is who the sentence names', () {
    final phone = Phone();
    phone.as('u-ananya');
    final batch = phone.read(batchByIdProvider(phone.read(nextTripProvider)!.batch.id))!;
    bool reads(String id) {
      phone.as(id);
      return phone.read(canViewRosterProvider(batch.id));
    }

    expect(whoSeesHealth, contains('the leader'));
    expect(reads(batch.leaderId!), isTrue);
    expect(whoSeesHealth, contains('the organiser'));
    expect(reads(batch.organiserId), isTrue);
    expect(whoSeesHealth, contains('the safety desk'));
    expect(reads('u-kabir'), isTrue);
    expect(reads('u-arjun'), isFalse, reason: 'another leader');
    expect(reads('u-rohan'), isFalse, reason: 'another organiser');
    expect(reads('u-ananya'), isFalse, reason: 'somebody on the same batch');
  });

  testWidgets('it is said wherever health is asked for', (tester) async {
    await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
    expect(find.textContaining(whoSeesHealth, skipOffstage: false), findsOneWidget);
    await pumpScreen(tester, const EditProfileScreen(), size: const Size(390, 5000));
    expect(find.textContaining(whoSeesHealth), findsOneWidget);
  });

  testWidgets('an iPhone is not said to keep it to itself', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpScreen(tester, const TrailReadyScreen(), as: 'u-ishaan');
    expect(find.textContaining('part of the backup', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('on this phone', skipOffstage: false), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
