import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/ridge_bar.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/phone/phone.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/leader/pass_camera.dart';

import '../support/camera.dart';
import '../support/every_page.dart' show pagesFor;
import '../support/launcher.dart';
import '../support/whole_app.dart';

/// A phone in a pocket, or in the hands of a small child: one thing after
/// another, at random and with hardly a pause. It gets to the moments nobody
/// thinks of, when two things happen at once.
///
/// Nothing may break on the way, and afterwards the app still does as it is
/// told. Everything follows from the seed, so a run that failed fails again. It
/// says what it did last, and when.
void main() {
  setUpAll(loadFonts);

  for (final role in Role.values) {
    for (final seed in [1, 2]) {
      testWidgets('a restless ${role.label.toLowerCase()}, seed $seed', (tester) async {
        final hand = await _RestlessHand.start(tester, role, seed);
        for (var step = 0; step < 40; step++) {
          await hand.doSomething();
          hand.looksWhole();
        }
        await hand.findsTheWayHome();
        // Without a screen reader: under one, Flutter itself stumbles now and then
        // over things that change this fast.
      }, semanticsEnabled: false);
    }
  }
}

class _RestlessHand {
  _RestlessHand._(this.tester, this.role, this.seed)
    : _dice = math.Random(seed * 100 + role.index),
      _begun = tester.binding.clock.now();

  final WidgetTester tester;
  final Role role;
  final int seed;
  final math.Random _dice;
  final _launcher = Launcher.install();
  late final WholeApp app;

  final DateTime _begun;
  Duration _leapt = Duration.zero;
  final _log = <String>[];

  /// A thumb that has been left lying on the glass.
  TestGesture? _thumb;

  Duration get _passed => tester.binding.clock.now().difference(_begun);
  Size get _screen => tester.view.physicalSize / tester.view.devicePixelRatio;

  static Future<_RestlessHand> start(WidgetTester tester, Role role, int seed) async {
    final hand = _RestlessHand._(tester, role, seed);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      Phone.channel,
      (_) async => null,
    );
    hand.app = await WholeApp.start(
      tester,
      as: accountOf(role),
      clock: () => testNow.add(hand._passed + hand._leapt),
      // Every other one on a tablet, which can be turned.
      size: (seed + role.index).isEven ? const Size(834, 1112) : const Size(390, 844),
      overrides: [passCameraProvider.overrideWithValue(() => TestCamera(CameraTrouble.refused))],
    );
    hand.app.container
        .read(settingsProvider.notifier)
        .change((settings) => settings.copyWith(reminders: true));
    await letSettle(tester, 3);
    return hand;
  }

  // What it does.

  Future<void> doSomething() async {
    final at = _passed.inMilliseconds;
    var left = _dice.nextInt(_habits.fold(0, (all, habit) => all + habit.$1));
    final (_, habit) = _habits.firstWhere((habit) => (left -= habit.$1) < 0);
    // Written down first: it may be the last thing it does.
    _log.add('');
    final what = await habit();
    final pause = 20 + 20 * _dice.nextInt(_dice.nextBool() ? 12 : 45);
    _log.last = '$at ms: $what, then $pause ms, at ${app.at}';
    await _wait(pause);
  }

  /// Everything it may do, and how often of a hundred times.
  late final _habits = <(int, Future<String> Function())>[
    (38, () => _tap()),
    (8, () => _tap(twice: true)),
    (5, _press),
    (14, _drag),
    (4, _leaveThumb),
    (9, _back),
    (4, _backFromTheEdge),
    (5, _type),
    (3, _putAway),
    (4, _callFromOutside),
    (3, _letTimePass),
    (1, _changeAccount),
    (2, _changeSettings),
  ];

  Future<String> _tap({bool twice = false}) async {
    final (at, what) = _something();
    await tester.tapAt(at);
    if (twice) {
      await _wait(60 + 20 * _dice.nextInt(8));
      await tester.tapAt(at);
    }
    return '${twice ? 'two taps' : 'tap'} on $what';
  }

  Future<String> _press() async {
    final (at, what) = _something();
    final long = 300 + _dice.nextInt(3700);
    final finger = await tester.startGesture(at);
    await _wait(long);
    await finger.up();
    return 'press of $long ms on $what';
  }

  Future<String> _drag() async {
    final (from, what) = _something();
    final way = Offset.fromDirection(
      _dice.nextInt(8) * math.pi / 4,
      30 + _dice.nextDouble() * _screen.height * .6,
    );
    final steps = 3 + _dice.nextInt(20);
    final finger = await tester.startGesture(from);
    for (var i = 1; i <= steps; i++) {
      await finger.moveTo(_onGlass(from + way * (i / steps)), timeStamp: _passed);
      await _wait(20);
    }
    await finger.up(timeStamp: _passed);
    return 'drag by ${way.dx.round()}, ${way.dy.round()} in ${steps * 20} ms from $what';
  }

  /// Puts a thumb down and leaves it there, or takes it off again.
  Future<String> _leaveThumb() async {
    if (_thumb case final thumb?) {
      _thumb = null;
      await thumb.up();
      return 'thumb off';
    }
    final (at, what) = _something();
    _thumb = await tester.startGesture(at);
    return 'thumb on $what';
  }

  Future<String> _back() async {
    await tester.binding.handlePopRoute();
    return 'back';
  }

  /// As Android tells it, which lets go of the page or thinks better of it.
  Future<String> _backFromTheEdge() async {
    Future<void> say(String method, [double? progress]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, {
              if (progress != null) ...{
                'touchOffset': [5.0, 300.0],
                'progress': progress,
                'swipeEdge': 0,
              },
            }),
          ),
          (_) {},
        );
    await say('startBackGesture', 0);
    for (var i = 1; i <= 6; i++) {
      await _wait(20);
      await say('updateBackGestureProgress', i / 10);
    }
    final goes = _dice.nextBool();
    await say(goes ? 'commitBackGesture' : 'cancelBackGesture');
    return 'back from the edge, ${goes ? 'and let go' : 'but not quite'}';
  }

  Future<String> _type() async {
    if (!tester.testTextInput.isVisible) {
      final fields = find.byType(EditableText).hitTestable();
      if (fields.evaluate().isEmpty) return _tap();
      await tester.tap(fields.first);
      await _wait(200);
    }
    if (!tester.testTextInput.isVisible) return 'tap on a field';
    final words = ['a', '42', 'Salma Khan', '9812345679', '  '][_dice.nextInt(5)];
    tester.testTextInput.enterText(words);
    return 'types "$words"';
  }

  Future<String> _putAway() async {
    final minutes = [0, 1, 45, 1440][_dice.nextInt(4)];
    await _thumb?.cancel();
    _thumb = null;
    for (final state in AppLifecycleState.values.skip(2)) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    _leapt += Duration(minutes: minutes);
    for (final state in AppLifecycleState.values.reversed.take(4).skip(1)) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    return 'put away for $minutes min';
  }

  /// A shortcut on the icon, a reminder, or a link to any page of theirs.
  Future<String> _callFromOutside() async {
    final reminders = app.board.up;
    switch (_dice.nextInt(3)) {
      case 0 when _launcher.items.isNotEmpty:
        final item = _launcher.items[_dice.nextInt(_launcher.items.length)];
        _launcher.tap(item.type);
        return 'shortcut ${item.type}';
      case 1 when reminders.isNotEmpty:
        final reminder = reminders[_dice.nextInt(reminders.length)];
        app.board.tap(reminder);
        return 'reminder ${reminder.route}';
      case _:
        final pages = pagesFor(app.container, app.container.read(roleProvider));
        final page = pages[_dice.nextInt(pages.length)];
        app.router.push(page).ignore();
        return 'link $page';
    }
  }

  Future<String> _letTimePass() async {
    final minutes = [3, 50, 600, 1440][_dice.nextInt(4)];
    _leapt += Duration(minutes: minutes);
    return '$minutes min pass';
  }

  /// The way the sheet with the demo accounts does it.
  Future<String> _changeAccount() async {
    while (_isSheetOpen) {
      await _back();
      await _wait(20);
    }
    final next = accountOf(Role.values[_dice.nextInt(Role.values.length)]);
    app.signInAs(next);
    app.router.go(Routes.home);
    return 'now $next';
  }

  Future<String> _changeSettings() async {
    final settings = app.container.read(settingsProvider.notifier);
    final isOn = _dice.nextBool();
    switch (_dice.nextInt(4)) {
      case 0:
        settings.change((s) => s.copyWith(themeMode: isOn ? 'dark' : 'light'));
        return isOn ? 'dark' : 'light';
      case 1:
        settings.change((s) => s.copyWith(reduceMotion: isOn));
        return isOn ? 'less movement' : 'full movement';
      case 2:
        final scale = isOn ? 2.0 : 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        return 'letters of $scale';
      case _:
        if (_screen.shortestSide > 600) tester.view.physicalSize = tester.view.physicalSize.flipped;
        return 'the screen is turned, if it is a large one';
    }
  }

  // What it sees.

  static final _tappable = find.byWidgetPredicate(
    (widget) => switch (widget) {
      Pressable(:final onTap) => onTap != null,
      InkResponse(:final onTap) => onTap != null,
      GestureDetector(:final onTap, :final onTapUp, :final onHorizontalDragUpdate) =>
        (onTap ?? onTapUp ?? onHorizontalDragUpdate) != null,
      EditableText() => true,
      _ => false,
    },
  );

  /// Something that answers a finger, or now and then any place at all.
  (Offset, String) _something() {
    final things = _tappable.hitTestable().evaluate().toList();
    if (things.isEmpty || _dice.nextInt(9) == 0) {
      final at = Offset(_dice.nextDouble() * _screen.width, _dice.nextDouble() * _screen.height);
      return (at, '${at.dx.round()}, ${at.dy.round()}');
    }
    final thing = things[_dice.nextInt(things.length)];
    final box = thing.renderObject! as RenderBox;
    final words = <String>[];
    void read(Element element) {
      if (element.widget case RichText(:final text)) words.add(text.toPlainText());
      element.visitChildren(read);
    }

    read(thing);
    final name = switch (thing.widget) {
      Pressable(:final label?) => label,
      _ when words.isNotEmpty => words.join(' '),
      final widget => '${widget.runtimeType}',
    }.replaceAll('\n', ' ');
    final at = _onGlass(box.localToGlobal(box.size.center(Offset.zero)));
    return (at, '"${name.length > 50 ? name.substring(0, 50) : name}"');
  }

  Offset _onGlass(Offset at) =>
      Offset(at.dx.clamp(1, _screen.width - 1), at.dy.clamp(1, _screen.height - 1));

  bool get _isSheetOpen {
    Route<Object?>? top;
    app.router.routerDelegate.navigatorKey.currentState?.popUntil((route) {
      top = route;
      return true;
    });
    return top is PopupRoute;
  }

  /// No error, a page on top, and words on it.
  void looksWhole() {
    if (tester.takeException() case final error?) _fails('$error');
    if (app.router.routerDelegate.currentConfiguration.isEmpty) _fails('There is no page left.');
    if (find.byType(RichText).evaluate().isEmpty) _fails('There is nothing on the screen.');
  }

  /// Back as often as it takes, and then from tab to tab.
  Future<void> findsTheWayHome() async {
    await _thumb?.up();
    await _wait(4000);
    if (app.container.read(sessionProvider).userId == null) app.signInAs(accountOf(role));
    for (var i = 0; i < 30 && (app.at != Routes.home || app.router.canPop()); i++) {
      final question = find.text('Leave without saving').hitTestable();
      if (question.evaluate().isNotEmpty) {
        await tester.tap(question);
      } else if (!await tester.binding.handlePopRoute()) {
        _fails('Back leaves the app at ${app.at}.');
      }
      await _wait(700);
    }
    if (app.at != Routes.home) _fails('Home cannot be reached from ${app.at}.');
    final tabs = Tabs.of(app.container.read(roleProvider));
    for (final tab in [tabs[1], tabs.last, tabs.first]) {
      await tester.tap(
        find.descendant(of: find.byType(RidgeBar), matching: find.text(tab.label)),
        warnIfMissed: false,
      );
      await _wait(900);
      looksWhole();
      if (app.at != tab.path) _fails('${tab.label} does not open.');
    }
    // Takes the app down, and waits for the timers of its last page.
    await tester.pumpWidget(const SizedBox());
    await _wait(5000);
    if (tester.takeException() case final error?) _fails('$error');
  }

  Never _fails(String what) => fail(
    '$what\n\nThe last steps of the ${role.label.toLowerCase()} with seed $seed:\n'
    '${_log.skip(math.max(0, _log.length - 20)).join('\n')}',
  );

  /// Frame by frame at first, while things are on the move.
  Future<void> _wait(int ms) async {
    for (var t = 0, step = 20; t < ms; t += step) {
      if (t >= 300) step = 100;
      await tester.pump(Duration(milliseconds: step));
    }
  }
}
