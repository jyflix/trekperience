import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/core/phone/screen_light.dart';

void main() {
  late List<(String, Object?)> asked;

  void listen(WidgetTester tester) {
    asked = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, (call) async {
      asked.add((call.method, call.arguments));
      return call.method == 'torch' ? true : null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, null),
    );
  }

  testWidgets('the screen stays lit while the page shows and lets go after it', (tester) async {
    listen(tester);
    await tester.pumpWidget(const ScreenLight(level: 1, child: SizedBox()));
    expect(asked, [('keepAwake', true), ('brightness', 1.0)]);
    asked.clear();
    await tester.pumpWidget(const SizedBox());
    expect(asked, [('keepAwake', false), ('brightness', null)]);
  });

  testWidgets('with two lights the last one decides, and one left keeps it on', (tester) async {
    listen(tester);
    Widget page({double? first, double? second, bool both = true}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          ScreenLight(key: const ValueKey(1), level: first, child: const SizedBox()),
          if (both) ScreenLight(key: const ValueKey(2), level: second, child: const SizedBox()),
        ],
      ),
    );
    await tester.pumpWidget(page(first: .3, second: .9));
    asked.clear();
    await tester.pumpWidget(page(first: .3, both: false));
    expect(asked, [('brightness', .3)]);
    asked.clear();
    await tester.pumpWidget(const SizedBox());
    expect(asked, [('keepAwake', false), ('brightness', null)]);
  });

  testWidgets('the background and a page on top give the screen back', (tester) async {
    listen(tester);
    final nav = GlobalKey<NavigatorState>();
    Route<void> page(Widget child) =>
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => child, transitionDuration: Duration.zero);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        navigatorKey: nav,
        onGenerateRoute: (_) => page(const ScreenLight(level: 1, child: SizedBox())),
      ),
    );
    asked.clear();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(asked, [('keepAwake', false), ('brightness', null)]);
    asked.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(asked, [('keepAwake', true), ('brightness', 1.0)]);
    asked.clear();

    nav.currentState!.push(page(const SizedBox())).ignore();
    await tester.pumpAndSettle();
    expect(asked, [('keepAwake', false), ('brightness', null)]);
    asked.clear();
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(asked, [('keepAwake', true), ('brightness', 1.0)]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a phone that does not answer is not an error', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(Phone.channel, null);
    await tester.runAsync(() async {
      expect(await Phone.torch(true), isFalse);
      await Phone.askToNotify();
    });
  });
}
