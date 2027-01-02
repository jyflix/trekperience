import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/data/live/position_source.dart';

/// What the phone's location service answers.
class _Service extends GeolocatorPlatform {
  LocationAccuracyStatus accuracy = LocationAccuracyStatus.precise;

  /// What it becomes once the app has asked a second time.
  LocationAccuracyStatus? afterAsking;
  LocationPermission permission = LocationPermission.whileInUse;
  Position? now, last;
  LocationSettings? settings;
  int asked = 0;

  /// How long it has to think before it knows where the phone was last.
  Future<void>? thinking;

  /// A stream that goes on, in place of the one position of [now].
  Stream<Position> Function()? goingOn;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    asked++;
    accuracy = afterAsking ?? accuracy;
    return permission;
  }

  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => accuracy;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    settings = locationSettings;
    return now ?? (throw TimeoutException('no sky', locationSettings?.timeLimit));
  }

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async {
    await thinking;
    return last;
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    settings = locationSettings;
    return goingOn?.call() ?? Stream.fromIterable([?now]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final clock = DateTime(2027, 1, 9, 19, 5);
  late _Service service;
  final source = GeolocatorSource(() => clock);

  /// Phones hand positions over in Greenwich time.
  Position at(DateTime time) => Position(
    latitude: 28.5562,
    longitude: 77.1,
    timestamp: time.toUtc(),
    accuracy: 12,
    altitude: 220,
    altitudeAccuracy: 3,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  setUp(() => GeolocatorPlatform.instance = service = _Service());

  test('never passes off where the phone was as where it is', () async {
    final old = DateTime(2027, 1, 6, 18, 40);
    service.last = at(old);
    expect(await source.current(), isNull);

    final seen = await source.look().first;
    expect(seen.at, old, reason: 'whoever looks for a place is told how old it is');
    expect(seen.at.isUtc, isFalse, reason: 'it is read out as the time of day here');
    expect(seen.isCurrentAt(clock), isFalse);

    service.last = at(clock.subtract(const Duration(minutes: 4)));
    expect((await source.current())!.ageAt(clock), const Duration(minutes: 4));
    service.now = at(clock);
    expect((await source.current())!.at, clock);
    expect([for (final fix in await source.look().toList()) fix.ageAt(clock).inMinutes], [4, 0]);
  });

  test('looks without asking, and stays silent without leave', () async {
    service
      ..permission = LocationPermission.denied
      ..now = at(clock);
    expect(await source.look().isEmpty, isTrue);
    expect(service.asked, 0);
  });

  test('says so when only a rough position is allowed', () async {
    service.accuracy = LocationAccuracyStatus.reduced;
    expect(await source.prepare(), GpsTrouble.rough);
    expect(service.asked, 1, reason: 'Android offers the exact one then');

    service
      ..accuracy = LocationAccuracyStatus.reduced
      ..afterAsking = LocationAccuracyStatus.precise;
    expect(await source.prepare(), isNull);
  });

  testWidgets('asks about notices before a walk, and never before an SOS', (tester) async {
    final asked = <String>[];
    void mock(Future<Object?> Function(MethodCall call)? answer) =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, answer);
    mock((call) async {
      asked.add(call.method);
      return null;
    });
    addTearDown(() => mock(null));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await source.prepare(), isNull);
    expect(asked, isEmpty);
    expect(await source.prepare(toRecord: true), isNull);
    expect(asked, ['askToNotify']);
    debugDefaultTargetPlatformOverride = null;
  });

  test('hears of a phone that stands still', () async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      await source.watch(title: '', text: '').drain<void>();
      expect(service.settings!.distanceFilter, 0, reason: platform.name);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  // The plugin has one stream for all, made the way the first of them asked for
  // it. Only that of a walk is kept alive with the screen off.
  test('a walk does not share the stream of a page that only looks', () async {
    final open = <LocationSettings?>[], others = <int>[];
    service.goingOn = () {
      final settings = service.settings;
      return StreamController<Position>(
        onListen: () {
          others.add(open.length);
          open.add(settings);
        },
        onCancel: () => open.remove(settings),
      ).stream;
    };
    var isOver = false;
    source.look().listen((_) {}, onDone: () => isOver = true);
    await pumpEventQueue();
    expect(open, hasLength(1));

    final walk = source.watch(title: 'Kalsubai', text: 'Recording').listen((_) {});
    await pumpEventQueue();
    expect(isOver, isTrue, reason: 'They can look again, on the stream of the walk.');
    expect(others, [0, 0]);
    await walk.cancel();
    expect(open, isEmpty);
  });

  test('a page that has gone asks for nothing more', () async {
    final known = Completer<void>();
    var streams = 0;
    service
      ..thinking = known.future
      ..goingOn = () {
        streams++;
        return const Stream.empty();
      };
    final eye = source.look().listen((_) {});
    await pumpEventQueue();
    await eye.cancel();
    known.complete();
    await pumpEventQueue();
    expect(streams, 0);
  });

  test('counts heights from the sea on every phone', () async {
    /// What the plugin hands over on Android.
    Position android(double lat, double lng, Map<String, double> heights) =>
        AndroidPosition.fromMap({
          'latitude': lat,
          'longitude': lng,
          'timestamp': clock.millisecondsSinceEpoch,
          'accuracy': 5.0,
          ...heights,
        });
    Future<double?> heightOf(Position position) async {
      service.now = position;
      final seen = await source.look().last;
      expect((await source.current())!.altitudeM, seen.altitudeM);
      return seen.altitudeM;
    }

    // Triund lies at 2,828 m, and satellites put it 40 m lower.
    final low = android(32.2572, 76.3525, {'altitude': 2788, 'ellipsoid_altitude': 2788});
    expect(await heightOf(low), closeTo(2828, 3));
    // A phone that has worked it out by itself is not put right twice.
    final right = android(32.2572, 76.3525, {'altitude': 2828, 'ellipsoid_altitude': 2788});
    expect(await heightOf(right), closeTo(2828, 3));
    final beach = android(14.55, 74.32, {'altitude': -83, 'ellipsoid_altitude': -83});
    expect(await heightOf(beach), closeTo(2, 3), reason: 'Gokarna');
    expect(await heightOf(android(14.55, 74.32, {})), isNull);

    // An iPhone counts from the sea.
    service.now = Position.fromMap({
      'latitude': 32.2572,
      'longitude': 76.3525,
      'timestamp': clock.millisecondsSinceEpoch,
      'altitude': 2828.0,
    });
    expect((await source.current())!.altitudeM, 2828);
  });

  test('never listens to the raw sentences of the satellites', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final asked = <LocationSettings?>[];
    await source.watch(title: '', text: '').drain<void>();
    asked.add(service.settings);
    await source.look().drain<void>();
    asked.add(service.settings);
    await source.current();
    asked.add(service.settings);
    debugDefaultTargetPlatformOverride = null;
    expect(asked.toSet(), hasLength(3));
    for (final settings in asked) {
      expect((settings! as AndroidSettings).useMSLAltitude, isFalse);
    }
  });

  test('of two positions the one that says more about now wins', () {
    Fix fix(Duration age, double accuracy) =>
        Fix(lat: 30, lng: 79, accuracyM: accuracy, at: clock.subtract(age));
    final paused = fix(const Duration(hours: 2), 6);
    final fresh = fix(Duration.zero, 30);
    final rough = fix(Duration.zero, 2000);
    final recent = fix(const Duration(minutes: 1), 6);
    expect(Fix.better(paused, fresh, clock), fresh);
    expect(Fix.better(paused, rough, clock), rough);
    expect(Fix.better(rough, recent, clock), recent, reason: 'nobody walks 2 km in a minute');
    expect(Fix.better(null, fresh, clock), fresh);
  });
}
