import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/studio_draft.dart';
import 'package:trekperience/domain/domain.dart';

import 'hand.dart';
import 'whole_app.dart';

/// Lets [ms] milliseconds pass, a frame every 16.
Future<void> frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A finger that comes down, stays for a moment and goes up again.
Future<void> press(WidgetTester tester, Offset at, {int holds = 48}) async {
  final finger = await tester.startGesture(at);
  await frames(tester, holds);
  await finger.up();
}

/// Two quick taps at one place, [pause] milliseconds apart.
Future<void> pressTwice(WidgetTester tester, Offset at, {int pause = 200}) async {
  await press(tester, at);
  await frames(tester, pause);
  await press(tester, at);
}

/// A finger that comes down at [from], goes [by] and stays there.
Future<TestGesture> carry(WidgetTester tester, Offset from, Offset by, {int ms = 160}) async {
  final finger = await tester.startGesture(from);
  final steps = ms ~/ 16;
  for (var i = 1; i <= steps; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    await finger.moveTo(from + by * (i / steps), timeStamp: Duration(milliseconds: 16 * i));
  }
  return finger;
}

/// The same, and up again at once.
Future<void> stroke(WidgetTester tester, Offset from, Offset by) async =>
    (await carry(tester, from, by)).up(timeStamp: const Duration(milliseconds: 170));

/// Two fingers on a trackpad that push what lies under the pointer at [at] by [by],
/// rest there for a moment and go up again.
Future<void> push(WidgetTester tester, Offset at, Offset by) async {
  final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
  await pad.panZoomStart(at);
  for (var i = 1; i <= 20; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    await pad.panZoomUpdate(
      at,
      pan: by * (i / 20),
      timeStamp: Duration(milliseconds: 16 * i),
    );
  }
  await frames(tester, 200);
  await pad.panZoomEnd(timeStamp: const Duration(milliseconds: 540));
}

/// Takes the thumb of the slide on screen to the top and rests there.
Future<TestGesture> holdSlideAtTop(WidgetTester tester) async {
  final box = tester.getRect(find.byType(SlideToConfirm).hitTestable());
  final start = box.centerLeft + const Offset(32, 0);
  final thumb = await carry(tester, start, Offset((box.width - 64) * .97, 0), ms: 400);
  await frames(tester, 400);
  return thumb;
}

/// Scrolls the page on top until [words] can be tapped, and says where.
Future<Offset> scrollTo(WidgetTester tester, String words) async {
  final page = pageOnTop(tester)!, there = find.text(words).hitTestable();
  while (there.evaluate().isEmpty && page.pixels < page.maxScrollExtent) {
    page.jumpTo(math.min(page.pixels + 200, page.maxScrollExtent));
    await letSettle(tester, 1);
  }
  return tester.getCenter(there.first);
}

/// The button that says [name], as a whole or to begin with.
Finder button(String name) => find
    .byWidgetPredicate((widget) => widget is Pressable && (widget.label ?? '').startsWith(name))
    .hitTestable();

/// Where the first of [those] is that lies well inside the screen.
Offset inReach(WidgetTester tester, Finder those) => [
  for (final element in those.evaluate())
    tester.getCenter(find.byElementPredicate((other) => other == element)),
].firstWhere((at) => at.dy > 320 && at.dy < 640);

/// Begins a walk to a fort in Maharashtra, from the tab of the trail.
Future<void> walkToHarihar(Hand hand) async {
  await hand.tap('Trail');
  await hand.tap('Another trek');
  await hand.type('Name, town or state', 'Harihar');
  await hand.tap('Harihar Fort');
  await hand.tap('Walk it here');
  await letSettle(hand.tester, 3);
}

/// At the desk of an admin: puts papers under the pile until one of [kind] lies on
/// top.
Future<Approval> lookFor(Hand hand, ApprovalKind kind) async {
  final waiting = [...hand.read(pendingApprovalsProvider)];
  while (waiting.first.kind != kind) {
    waiting.add(waiting.removeAt(0));
    await hand.tap('Put it under the others');
  }
  return waiting.first;
}

/// Takes calls instead of the phone, and writes down who was rung.
List<String> listenToTheDialler() {
  final rung = <String>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') rung.add((call.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return rung;
}

/// A trek in the studio with nothing missing: three days from Sankri over a top.
/// The second of them can be left out.
final wholeTrek = StudioDraft(
  name: 'Test Ridge',
  state: 'Uttarakhand',
  region: TrekRegion.garhwal,
  district: 'Uttarkashi',
  baseName: 'Sankri',
  baseAltitudeM: 1950,
  baseAt: (lat: 31.0783, lng: 78.1847),
  days: const [
    StudioDay(key: 1, place: 'High Meadow', km: 6, hours: 4, altitudeM: 2900),
    StudioDay(key: 2, place: 'Lower Meadow', km: 5, hours: 3, altitudeM: 2700),
    StudioDay(
      key: 3,
      place: 'Sankri',
      km: 9.5,
      hours: 6,
      altitudeM: 1950,
      top: StudioTop(name: 'The Top', altitudeM: 3600),
    ),
  ],
  best: const {4, 5},
  safetyNote: 'The stream rises after noon. Cross it before ten.',
  sources: 'Walked it with two groups in October\nhttps://forest.example.in/test-ridge',
  checkedOn: DateTime(2026, 10, 14),
  tagline: 'A short way to a long view',
  story: 'Through oak and over grass to a ridge from where you see it all.',
  priceInr: 6500,
);
