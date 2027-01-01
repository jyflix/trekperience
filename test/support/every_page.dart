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

import 'hand.dart' show pageOnTop;
import 'reading.dart';
import 'whole_app.dart';

/// The phones and the people that every page has to suit.
const looks = <Look>[
  (name: 'by day', dark: false, still: false, text: 1, size: Size(390, 844)),
  (name: 'in the dark', dark: true, still: false, text: 1, size: Size(360, 720)),
  (
    name: 'small phone, large text, no motion',
    dark: false,
    still: true,
    text: 2,
    size: Size(320, 640),
  ),
];

typedef Look = ({String name, bool dark, bool still, double text, Size size});

Future<WholeApp> startLooking(WidgetTester tester, Look look, {String? as}) => WholeApp.start(
  tester,
  as: as,
  dark: look.dark,
  still: look.still,
  textScale: look.text,
  size: look.size,
);

/// Every page for [role], in every look, and what has gone.
void testEveryPage(Role role) {
  for (final look in looks) {
    testWidgets('${role.label}, ${look.name}', (tester) async {
      final app = await startLooking(tester, look, as: accountOf(role));
      await walkPages(app, [...tabsFor(role), ...pagesFor(app.container, role)]);
    });
  }

  testWidgets('${role.label}: what does not exist', (tester) async {
    final app = await WholeApp.start(tester, as: accountOf(role));
    await walkPages(app, pagesGone);
  });
}

/// Every page for [role] once [prepare] has made something unusual of the day,
/// in the look that is hardest to fit and the one in which everything moves.
void testUnusual(String name, Role role, void Function(ProviderContainer read) prepare) {
  for (final look in [looks.first, looks.last]) {
    testWidgets('$name, ${look.name}', (tester) async {
      final app = await startLooking(tester, look);
      prepare(app.container);
      await letSettle(tester);
      await walkPages(app, [...tabsFor(role), ...pagesFor(app.container, role)]);
    });
  }
}

/// Every tab that [role] may open, also those that are not in the bar.
Iterable<String> tabsFor(Role role) => {
  for (final tab in Tabs.of(role)) tab.path,
  Routes.explore,
  Routes.learn,
  Routes.campfire,
};

/// Every page that [role] can get to from there.
List<String> pagesFor(ProviderContainer read, Role role) {
  final trips = read.read(myTripsProvider);
  final logs = read.read(myLogsProvider);
  final batches = read.read(myBatchesProvider);
  return [
    Routes.welcomeAgain,
    Routes.match,
    Routes.trailReady,
    Routes.roleArrival,
    Routes.season,
    Routes.longWeekends,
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
    if (RolePolicy.can(role, Permission.bookTreks))
      for (final batch
          in read.read(batchesProvider).where((batch) => batch.status == BatchStatus.open).take(1))
        Routes.book(batch.trekId, batchId: batch.id),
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
      for (final batch in {?read.read(onTrailBatchProvider), ...batches.reversed.take(1)}) ...[
        Routes.health(batch.id),
        Routes.headcount(batch.id),
        Routes.briefing(batch.id),
        Routes.room(batch.id),
      ],
    if (role == Role.leader) ...[Routes.scan, Routes.incident('in-batch')],
    if (role == Role.organiser) ...[
      Routes.newBatch,
      if (batches.isNotEmpty) ...[
        Routes.editBatch(batches.first.id),
        Routes.editBatch(batches.last.id),
        Routes.room(batches.last.id),
      ],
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
final pagesGone = <String>[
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

/// Opens [paths] one after the other, scrolls each to its end and writes down
/// whatever goes wrong: exceptions, things that do not fit, words broken in two
/// or written twice, buttons and sliders without a name or too small to hit.
Future<void> walkPages(WholeApp app, Iterable<String> paths) async {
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
      pageOnTop(tester)?.jumpTo(0);
      await tester.pump(const Duration(milliseconds: 600));
      for (final guideline in [iOSTapTargetGuideline, labeledTapTargetGuideline]) {
        final verdict = await guideline.evaluate(tester);
        if (!verdict.passed) {
          for (final line in verdict.reason!.split('\n').where((l) => l.contains('expected'))) {
            problems.add('$where: $line');
          }
        }
      }
      void read() {
        problems
          ..addAll([for (final word in splitWords(tester)) '$where: "$word" is broken in two'])
          ..addAll([for (final words in saidTwice()) '$where: "$words" says it twice'])
          ..addAll([for (final at in namelessSliders(tester)) '$where: nothing says what $at is'])
          ..addAll([for (final size in smallAndSilent(tester)) '$where: a button of only $size']);
      }

      read();
      await _scrollThrough(tester, read);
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
Future<void> _scrollThrough(WidgetTester tester, void Function() read) async {
  final page = pageOnTop(tester);
  if (page == null) return;
  for (var step = 0; step < 14 && page.pixels < page.maxScrollExtent; step++) {
    page.jumpTo(math.min(page.maxScrollExtent, page.pixels + page.viewportDimension * .8));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    read();
    if (!page.hasContentDimensions) return;
  }
}
