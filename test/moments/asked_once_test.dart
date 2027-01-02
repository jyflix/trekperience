import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// The plugin's own base class is the only way to stand in for a gallery.
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/data/live/position_source.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/trail/compass_screen.dart';
import 'package:trekperience/features/you/settings_screen.dart';

import '../support/hand.dart';
import '../support/moments.dart';
import '../support/whole_app.dart';

/// The phone's own question takes a third of a second to come up. Until then the
/// app still hears every tap, and the phone turns a second question down at once.
/// That is no answer, and the app must not take it for one.
void main() {
  setUpAll(loadFonts);

  testWidgets('whether reminders may be shown', (tester) async {
    final phone = _Notifications();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, phone.call);
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );
    FlutterLocalNotificationsPlatform.instance = AndroidFlutterLocalNotificationsPlugin();
    final app = await pumpScreen(
      tester,
      const SettingsScreen(),
      as: accountOf(Role.member),
      overrides: [reminderBoardProvider.overrideWithValue(PhoneReminderBoard())],
    );
    final row = find.text('Remind me of trips');
    await tester.ensureVisible(row);
    await letSettle(tester, 1);
    await pressTwice(tester, tester.getCenter(row), pause: 120);
    await letSettle(tester, 1);
    final off = find.textContaining('Notifications are off for this app');
    expect(off, findsNothing, reason: 'The phone is still asking');
    phone.question!.complete(phone.allowed = true);
    await letSettle(tester, 1);
    expect(app.read(settingsProvider).reminders, isTrue);
    expect(off, findsNothing, reason: 'They have just allowed them');
  });

  testWidgets('which photos belong to an entry of the journal', (tester) async {
    final gallery = _Gallery();
    ImagePickerPlatform.instance = gallery;
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    await hand.app.go(Routes.journalEntry('lg-ananya-1'), 2);
    final add = find.text('Add photos');
    await tester.ensureVisible(add);
    await letSettle(tester, 1);
    await pressTwice(tester, tester.getCenter(add), pause: 120);
    await letSettle(tester, 1);
    expect(find.textContaining('Your photos would not open'), findsNothing);
    gallery.open!.complete(const []);
    await letSettle(tester, 1);
    expect(tester.takeException(), isNull);
    await hand.putDown();
  });

  testWidgets('with whom to share a trek', (tester) async {
    // The phone answers when its sheet is closed again.
    final sheets = <Completer<String>>[];
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (_) => (sheets..add(Completer())).last.future);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final hand = await Hand.open(tester, as: accountOf(Role.member));
    hand.app.router.push(Routes.trek('kedarkantha')).ignore();
    await letSettle(tester, 2);
    final share = tester.getCenter(button('Share').first);
    await pressTwice(tester, share, pause: 120);
    await letSettle(tester, 1);
    expect(sheets, hasLength(1));
    sheets.single.complete('');
    await letSettle(tester, 1);
    await press(tester, share);
    await letSettle(tester, 1);
    expect(sheets, hasLength(2), reason: 'The first one is closed, and this is another wish');
    sheets.last.complete('');
    await hand.putDown();
  });

  testWidgets('whether the compass may know where it is', (tester) async {
    final phone = _Places();
    GeolocatorPlatform.instance = phone;
    await pumpScreen(
      tester,
      const CompassScreen(),
      as: accountOf(Role.explorer),
      gps: GeolocatorSource(() => testNow),
    );
    await letSettle(tester, 4);
    final sun = find.byIcon(Icons.wb_twilight_rounded);
    await pressTwice(tester, tester.getCenter(sun), pause: 120);
    await letSettle(tester, 1);
    expect(find.textContaining('No position found'), findsNothing);
    phone.answer(LocationPermission.whileInUse);
    await letSettle(tester, 2);
    expect(sun, findsNothing, reason: 'It is on the ring, now that they have said yes');
  });

  test('two parts of the app that want to know where it is wait for one answer', () async {
    final phone = _Places();
    GeolocatorPlatform.instance = phone;
    final source = GeolocatorSource(() => testNow);
    final walk = source.prepare(), place = source.current(ask: true);
    await pumpEventQueue();
    expect(phone.asked, 1);
    phone.answer(LocationPermission.whileInUse);
    expect(await walk, isNull);
    expect(await place, isNotNull);

    // A no is no for good, and the next time it is asked again.
    phone.permission = LocationPermission.denied;
    final again = source.prepare();
    await pumpEventQueue();
    expect(phone.asked, 2);
    phone.answer(LocationPermission.denied);
    expect(await again, GpsTrouble.denied);
  });
}

/// Android's notifications, before the app was allowed to show any.
class _Notifications {
  bool allowed = false;
  Completer<bool>? question;

  Future<Object?> call(MethodCall call) async {
    switch (call.method) {
      case 'requestNotificationsPermission':
        if (question != null) throw PlatformException(code: 'permissionRequestInProgress');
        return (question = Completer()).future;
      case 'areNotificationsEnabled':
        return allowed;
      case 'getNotificationChannels':
        return const <Object?>[];
      default:
        return null;
    }
  }
}

/// Android's gallery.
class _Gallery extends ImagePickerPlatform {
  Completer<List<XFile>>? open;

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) {
    if (open != null) throw PlatformException(code: 'already_active');
    return (open = Completer()).future;
  }
}

/// Android's location service, before the app was allowed to use it.
class _Places extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.denied;
  int asked = 0;
  Completer<LocationPermission>? _question;

  void answer(LocationPermission permission) {
    this.permission = permission;
    _question!.complete(permission);
    _question = null;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    asked++;
    if (_question != null) return LocationPermission.denied;
    return (_question = Completer()).future;
  }

  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => LocationAccuracyStatus.precise;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async => Position(
    latitude: 30.1833,
    longitude: 79.6,
    timestamp: testNow.toUtc(),
    accuracy: 12,
    altitude: 2300,
    altitudeAccuracy: 3,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async => null;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) => const Stream.empty();
}
