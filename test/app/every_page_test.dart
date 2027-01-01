import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/app/tabs.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/whole_app.dart';

/// Opens every page as everyone who may see it, scrolls it to its end and
/// writes down whatever goes wrong: exceptions, things that do not fit, buttons
/// without a name or too small to hit.
void main() {
  // Or every letter is a wide square, and text that fits on a phone does not
  // fit here.
  setUpAll(loadFonts);

  const looks = <({String name, bool dark, bool still, double text, Size size})>[
    (name: 'by day', dark: false, still: false, text: 1, size: Size(390, 844)),
    (name: 'in the dark', dark: true, still: false, text: 1, size: Size(360, 720)),
    (
      name: 'small phone, large text, no motion',
      dark: false,
      still: true,
      text: 1.6,
      size: Size(320, 640),
    ),
  ];

  for (final role in Role.values) {
    for (final look in looks) {
      testWidgets('${role.label}, ${look.name}', (tester) async {
        final app = await WholeApp.start(
          tester,
          as: accountOf(role),
          dark: look.dark,
          still: look.still,
          textScale: look.text,
          size: look.size,
        );
        await _walk(app, [..._tabs(role), ..._pages(app.container, role)]);
      });
    }

    testWidgets('${role.label}: what does not exist', (tester) async {
      final app = await WholeApp.start(tester, as: accountOf(role));
      await _walk(app, _nowhere);
    });
  }

  for (final look in looks) {
    testWidgets('Signed out, ${look.name}', (tester) async {
      final app = await WholeApp.start(
        tester,
        dark: look.dark,
        still: look.still,
        textScale: look.text,
        size: look.size,
      );
      await _walk(app, [
        Routes.welcome,
        Routes.helplines,
        Routes.lantern,
        Routes.compass,
        Routes.sky(),
      ]);
      await _walk(app, const [Routes.signIn]);
    });
  }
}

Iterable<String> _tabs(Role role) => {
  for (final tab in Tabs.of(role)) tab.path,
  Routes.explore,
  Routes.learn,
  Routes.campfire,
};

List<String> _pages(ProviderContainer read, Role role) {
  final trips = read.read(myTripsProvider);
  final logs = read.read(myLogsProvider);
  final batches = read.read(myBatchesProvider);
  return [
    Routes.match,
    Routes.trailReady,
    Routes.season,
    Routes.saved,
    Routes.compare('goechala', 'triund'),
    // One that is closed, one with a warning, one by the sea.
    for (final id in ['kashmir-great-lakes', 'kedarkantha', 'gokarna-coast']) ...[
      Routes.trek(id),
      Routes.route(id),
      Routes.weather(id),
      Routes.packing(id),
      Routes.permits(id),
      if (RolePolicy.can(role, Permission.bookTreks)) Routes.book(id),
    ],
    Routes.sos,
    Routes.altitudeCheck,
    Routes.lantern,
    Routes.compass,
    Routes.sky(),
    Routes.sky('triund'),
    Routes.helplines,
    Routes.prepare,
    Routes.training,
    Routes.lesson(lessons.first.id),
    Routes.lesson(lessons.last.id),
    Routes.post('po-packing'),
    Routes.post('po-buddy-1'),
    Routes.buddies,
    Routes.passport,
    Routes.journal,
    Routes.trips,
    Routes.editProfile,
    Routes.notifications,
    Routes.settings,
    Routes.credits,
    for (final trip in trips) ...[
      Routes.pass(trip.booking.id),
      if (trip == trips.first) Routes.split(trip.booking.id),
      if (trip == trips.first) Routes.room(trip.batch.id),
    ],
    for (final log in logs.take(2)) ...[
      Routes.journalEntry(log.id),
      Routes.recap(log.id),
      Routes.certificate(log.id),
    ],
    if (RolePolicy.can(role, Permission.postStories)) Routes.compose,
    if (RolePolicy.can(role, Permission.applyForRole)) Routes.apply,
    if (role == Role.leader)
      for (final batch in {read.read(onTrailBatchProvider)!, batches.last}) ...[
        Routes.health(batch.id),
        Routes.headcount(batch.id),
        Routes.briefing(batch.id),
        Routes.room(batch.id),
      ],
    if (role == Role.leader) ...[Routes.scan, Routes.incident('in-batch')],
    if (role == Role.organiser) ...[
      Routes.newBatch,
      Routes.editBatch(batches.first.id),
      Routes.editBatch(batches.last.id),
      Routes.room(batches.last.id),
      Routes.studio,
      Routes.assign,
      Routes.payouts,
    ],
    if (role == Role.admin) ...[
      for (final id in [DemoAccounts.member, DemoAccounts.leader, DemoAccounts.admin, 'u-pankaj'])
        Routes.person(id),
      Routes.incident('in-sos'),
      Routes.moderation,
      Routes.broadcast,
      Routes.controls,
      Routes.audit,
      Routes.payouts,
    ],
  ];
}

/// Links from old notices, to things that have gone.
final _nowhere = <String>[
  '/no/such/page',
  for (final open in <String Function(String)>[
    Routes.trek,
    Routes.route,
    Routes.weather,
    Routes.sky,
    Routes.book,
    Routes.pass,
    Routes.split,
    Routes.room,
    Routes.recap,
    Routes.packing,
    Routes.permits,
    Routes.lesson,
    Routes.post,
    Routes.journalEntry,
    Routes.certificate,
    Routes.health,
    Routes.headcount,
    Routes.briefing,
    Routes.incident,
    Routes.editBatch,
    Routes.person,
  ])
    open('gone'),
  '/compare',
  Routes.compare('gone', 'gone'),
];

Future<void> _walk(WholeApp app, Iterable<String> paths) async {
  final tester = app.tester;
  final semantics = tester.ensureSemantics();
  final problems = <String>{};
  var where = '';

  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.exceptionAsString().split('\n').first;
    final culprit = details.informationCollector
        ?.call()
        .map((node) => node.toString())
        .firstWhere((text) => text.contains('.dart'), orElse: () => '');
    problems.add('$where: $text ${culprit?.trim() ?? ''}');
  };
  try {
    for (final path in paths) {
      where = path;
      await app.go(path);
      // A link that leads nowhere ends on a tab that was scrolled before. Rows
      // half under its header would count as too small.
      _pageOf(tester)?.jumpTo(0);
      await tester.pump(const Duration(milliseconds: 600));
      for (final guideline in [iOSTapTargetGuideline, labeledTapTargetGuideline]) {
        final verdict = await guideline.evaluate(tester);
        if (!verdict.passed) {
          for (final line in verdict.reason!.split('\n').where((l) => l.contains('expected'))) {
            problems.add('$where: $line');
          }
        }
      }
      await _scrollThrough(tester);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  } finally {
    FlutterError.onError = report;
    semantics.dispose();
  }
  expect(problems, isEmpty, reason: '${problems.length} problems\n${problems.join('\n')}');
}

/// Lists build as they scroll, so what is further down has to come into view
/// before it can go wrong.
Future<void> _scrollThrough(WidgetTester tester) async {
  final page = _pageOf(tester);
  if (page == null) return;
  for (var step = 0; step < 14 && page.pixels < page.maxScrollExtent; step++) {
    page.jumpTo(math.min(page.maxScrollExtent, page.pixels + page.viewportDimension * .8));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    if (!page.hasContentDimensions) return;
  }
}

/// The largest thing that scrolls up and down.
ScrollPosition? _pageOf(WidgetTester tester) {
  final pages = [
    for (final element in find.byType(Scrollable).hitTestable().evaluate())
      if ((element as StatefulElement).state case final ScrollableState state
          when state.position.axis == Axis.vertical && state.position.hasContentDimensions)
        state.position,
  ]..sort((a, b) => b.viewportDimension.compareTo(a.viewportDimension));
  return pages.firstOrNull;
}
