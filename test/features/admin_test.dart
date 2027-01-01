import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/app/routes.dart';
import 'package:trekperience/core/motion/confirm.dart';
import 'package:trekperience/core/ui/controls.dart';
import 'package:trekperience/core/util/format.dart';
import 'package:trekperience/data/store/approvals.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/data/store/bookings.dart';
import 'package:trekperience/data/store/clock.dart';
import 'package:trekperience/data/store/guard.dart';
import 'package:trekperience/data/store/incidents.dart';
import 'package:trekperience/data/store/journal.dart';
import 'package:trekperience/data/store/json_store.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/session.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';
import 'package:trekperience/domain/domain.dart';
import 'package:trekperience/features/admin/admin_overview_screen.dart';
import 'package:trekperience/features/admin/approvals_screen.dart';
import 'package:trekperience/features/admin/audit_screen.dart';
import 'package:trekperience/features/admin/broadcast_screen.dart';
import 'package:trekperience/features/admin/controls_screen.dart';
import 'package:trekperience/features/admin/desk_data.dart';
import 'package:trekperience/features/admin/flag_words.dart';
import 'package:trekperience/features/admin/marked_text.dart';
import 'package:trekperience/features/admin/moderation_screen.dart';
import 'package:trekperience/features/admin/people_filter.dart';
import 'package:trekperience/features/admin/people_screen.dart';
import 'package:trekperience/features/admin/person_record.dart';
import 'package:trekperience/features/admin/person_screen.dart';
import 'package:trekperience/features/admin/record_filter.dart';
import 'package:trekperience/features/admin/reported_post.dart';
import 'package:trekperience/features/admin/role_words.dart';
import 'package:trekperience/features/admin/running_time.dart';
import 'package:trekperience/features/admin/safety_desk_screen.dart';
import 'package:trekperience/features/admin/starting_points.dart';
import 'package:trekperience/features/admin/trek_switches.dart';

import '../support/whole_app.dart';

const _admin = 'u-kabir', _member = 'u-ananya', _explorer = 'u-ishaan';

extension on ProviderContainer {
  /// Hands the phone to somebody else.
  void handTo(String userId) => read(sessionProvider.notifier).signInAs(userId);

  /// What the signed-in admin did last.
  String get lastLine => read(auditProvider).first.text;
}

Matcher _refuses(Refusal reason) =>
    throwsA(isA<StoreRefusal>().having((refusal) => refusal.reason, 'reason', reason));

/// A button by its words, sunny or quiet.
Finder _button(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is SunButton && widget.label == label) ||
      (widget is QuietButton && widget.label == label),
);

Future<void> _tap(WidgetTester tester, Finder what, [int seconds = 2]) async {
  // In the middle, clear of the title that stays at the top.
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump();
  await tester.tap(what);
  await letSettle(tester, seconds);
}

Future<void> _slide(WidgetTester tester) async {
  await tester.drag(find.byType(SlideToConfirm), const Offset(400, 0));
  await letSettle(tester, 3);
}

void main() {
  setUpAll(loadFonts);

  group('approvals', () {
    testWidgets('a yes makes somebody a leader, after a last look', (tester) async {
      final app = await pumpScreen(
        tester,
        const ApprovalsScreen(),
        as: _admin,
        tab: Routes.approvals,
      );
      final request = app.read(pendingApprovalsProvider).first;
      expect(request.kind, ApprovalKind.leaderRole);

      await _tap(tester, _button('Approve'));
      expect(app.read(userByIdProvider(request.userId))!.role, Role.member);
      await _tap(tester, _button('Make them a trek leader'), 4);

      expect(app.read(userByIdProvider(request.userId))!.role, Role.leader);
      expect(app.lastLine, startsWith('Approved '));
      app.handTo(request.userId);
      expect(app.read(roleProvider), Role.leader);
      expect(app.read(guardProvider).can(Permission.logHealth), isTrue);
      expect(app.read(myNoticesProvider).first.title, 'You are now a trek leader');
    });

    testWidgets('a no needs a reason, and it arrives word for word', (tester) async {
      final app = await pumpScreen(
        tester,
        const ApprovalsScreen(),
        as: _admin,
        tab: Routes.approvals,
      );
      final request = app.read(pendingApprovalsProvider).first;
      await _tap(tester, _button('Refuse'));
      final refuse = find.byWidgetPredicate(
        (widget) => widget is SunButton && widget.label.startsWith('Refuse and tell'),
      );
      expect(tester.widget<SunButton>(refuse).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(tester.widget<SunButton>(refuse).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Send the BMC paper again.');
      await tester.pump();
      await _tap(tester, refuse, 4);

      expect(app.read(userByIdProvider(request.userId))!.role, Role.member);
      app.handTo(request.userId);
      expect(app.read(myNoticesProvider).first.body, 'Send the BMC paper again.');
    });

    testWidgets('thinking better of it leaves the paper on the pile', (tester) async {
      final app = await pumpScreen(
        tester,
        const ApprovalsScreen(),
        as: _admin,
        tab: Routes.approvals,
      );
      final before = app.read(pendingApprovalsProvider).length;
      await _tap(tester, _button('Approve'));
      await _tap(tester, _button('Not yet'));
      expect(app.read(pendingApprovalsProvider), hasLength(before));
      expect(tester.widget<SunButton>(_button('Approve')).onPressed, isNotNull);
    });

    testWidgets('the answers stay whole words on every phone', (tester) async {
      for (final (width, scale) in [(360.0, 1.0), (320.0, 1.0), (390.0, 1.2), (320.0, 1.6)]) {
        await pumpScreen(
          tester,
          const ApprovalsScreen(),
          as: _admin,
          tab: Routes.approvals,
          size: Size(width, 640),
          textScale: scale,
        );
        for (final word in ['Approve', 'Refuse']) {
          final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: _button(word), matching: find.text(word)),
          );
          expect(
            text.size.width,
            greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
            reason: '$word at $width, $scale',
          );
        }
      }
    });

    testWidgets('a hard one can wait under the others', (tester) async {
      final app = await pumpScreen(
        tester,
        const ApprovalsScreen(),
        as: _admin,
        tab: Routes.approvals,
      );
      final pile = app.read(pendingApprovalsProvider);
      // What the paper on top is about. The one under it can be seen too, but
      // not touched.
      Finder about(Approval approval) => find
          .textContaining(
            approval.trekId == null
                ? app.read(userByIdProvider(approval.userId))!.name
                : app.read(trekByIdProvider(approval.trekId!))!.name,
          )
          .hitTestable();
      expect(about(pile.first), findsWidgets);
      for (final next in [...pile.skip(1), pile.first]) {
        await _tap(tester, find.bySemanticsLabel('Put it under the others'));
        expect(about(next), findsWidgets, reason: next.id);
      }
      expect(app.read(pendingApprovalsProvider), pile, reason: 'nothing is decided');
    });

    testWidgets('a listing that is approved can be found by trekkers', (tester) async {
      final app = await pumpScreen(
        tester,
        const ApprovalsScreen(),
        as: _admin,
        tab: Routes.approvals,
      );
      bool listed(String id) => app.read(liveTreksProvider).any((trek) => trek.id == id);
      // Work through the pile until a listing lies on top.
      while (app.read(pendingApprovalsProvider).first.kind != ApprovalKind.trekListing) {
        final request = app.read(pendingApprovalsProvider).first;
        app.read(approvalsProvider.notifier).decide(request.id, false, 'Later.');
      }
      await letSettle(tester, 3);
      final trekId = app.read(pendingApprovalsProvider).first.trekId!;
      expect(listed(trekId), isFalse);
      await _tap(tester, _button('Approve'), 4);
      expect(listed(trekId), isTrue);
      app.handTo(_member);
      expect(listed(trekId), isTrue);
    });
  });

  group('people', () {
    testWidgets('suspending takes a reason, tells them, and stops booking', (tester) async {
      final app = await pumpScreen(tester, const PersonScreen(userId: _member), as: _admin);
      await _tap(tester, _button('Suspend'));
      await _tap(tester, find.text('A false SOS'));
      await _tap(tester, _button('Suspend Ananya'), 3);

      expect(app.read(userByIdProvider(_member))!.suspended, isTrue);
      expect(app.lastLine, contains('Suspended Ananya Deshmukh'));
      app.handTo(_member);
      expect(app.read(myNoticesProvider).first.body, contains('A false SOS'));
      expect(app.read(guardProvider).can(Permission.bookTreks), isFalse);
      expect(() => _book(app), _refuses(Refusal.suspended));
      // The one thing nobody can take away.
      expect(app.read(guardProvider).can(Permission.raiseSos), isTrue);
    });

    testWidgets('suspending says what it means for everybody else', (tester) async {
      Future<ProviderContainer> ask(String userId) async {
        final app = await pumpScreen(tester, PersonScreen(userId: userId), as: _admin);
        await _tap(tester, _button('Suspend'));
        return app;
      }

      final app = await ask('u-rohan');
      final selling = app.read(personRecordProvider('u-rohan')).selling;
      expect(
        find.textContaining('${selling.length} batches of theirs would stop selling'),
        findsOne,
      );
      await ask('u-arjun');
      expect(find.textContaining('would need another leader'), findsOne);
      await ask(_member);
      expect(find.textContaining('stay booked. They can cancel'), findsOne);
      await ask('u-lucky');
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    });

    testWidgets('batches left behind by an organiser can be called off, one at a time', (
      tester,
    ) async {
      final app = await pumpScreen(tester, const PersonScreen(userId: 'u-meera'), as: _admin);
      expect(find.text('Batches nobody runs'), findsNothing);
      app.read(usersProvider.notifier).setSuspended('u-meera', true, reason: 'Not real');
      await letSettle(tester);
      expect(find.text('Batches nobody runs'), findsOne);

      final batch = app
          .read(personRecordProvider('u-meera'))
          .selling
          .firstWhere(
            (batch) => batch.status == BatchStatus.open && app.read(headsProvider(batch.id)) > 0,
          );
      final trek = app.read(trekByIdProvider(batch.trekId))!;
      final booked = app
          .read(batchBookingsProvider(batch.id))
          .where((booking) => !booking.isCancelled)
          .toList();
      await _tap(tester, find.textContaining('${Format.range(batch.start, batch.end)}, ').first);
      expect(find.textContaining('No real money moves'), findsOne);
      await _slide(tester);
      expect(
        app.read(batchByIdProvider(batch.id))!.status,
        BatchStatus.open,
        reason: 'not without a reason',
      );
      await _tap(tester, find.text('The organiser cannot run it'));
      await _slide(tester);

      expect(app.read(batchByIdProvider(batch.id))!.status, BatchStatus.cancelled);
      expect(app.lastLine, contains('Cancelled ${trek.name}'));
      for (final booking in booked) {
        expect(app.read(bookingByIdProvider(booking.id))!.refundInr, booking.fare.total);
      }
      app.read(usersProvider.notifier).setSuspended('u-meera', false, reason: 'Sorted out');
      await letSettle(tester);
      expect(find.text('Batches nobody runs'), findsNothing);
    });

    testWidgets('the treks somebody walked are the ones in their passport', (tester) async {
      final app = await pumpScreen(tester, const SizedBox(), as: _member);
      for (final user in app.read(usersProvider)) {
        app.handTo(user.id);
        expect(
          app.read(personRecordProvider(user.id)).walked,
          app.read(passportProvider).totals.treks,
          reason: user.name,
        );
      }
      expect(app.read(personRecordProvider(_member)).walked, greaterThan(0));
    });

    testWidgets('a new role is painted on, and holds on their phone', (tester) async {
      final app = await pumpScreen(tester, const PersonScreen(userId: _member), as: _admin);
      await _tap(tester, _button('Change role'));
      await _tap(tester, find.text('Organiser'));
      await _slide(tester);
      app.handTo(_member);
      expect(app.read(roleProvider), Role.organiser);
      expect(app.read(guardProvider).can(Permission.bookTreks), isFalse);
    });

    testWidgets('your own account has no buttons, and says why', (tester) async {
      await pumpScreen(tester, const PersonScreen(userId: _admin), as: _admin);
      expect(_button('Suspend'), findsNothing);
      expect(_button('Change role'), findsNothing);
      expect(find.textContaining('This is your own account'), findsOneWidget);
    });

    testWidgets('typing finds people', (tester) async {
      await pumpScreen(tester, const PeopleScreen(), as: _admin, tab: Routes.people);
      await tester.enterText(find.byType(TextField), 'stanzin');
      await letSettle(tester);
      // The title, and the small one that stays when it is scrolled away.
      expect(find.text('1 of 40 people'), findsWidgets);
      await tester.tap(find.text('Stanzin Dolma'));
      await letSettle(tester);
      expect(pushed, [Routes.person('u-stanzin')]);
    });

    test('names are found the way they sound', () {
      expect(spoken('Meenakshi'), spoken('Minakshi'));
      expect(spoken("D'Souza"), spoken('Dsouza'));
    });

    test('what a role brings comes from the permissions', () {
      final up = roleChange(Role.member, Role.leader);
      expect(up.gains, contains('Log health rounds'));
      expect(up.losses, isEmpty);
      expect(roleChange(Role.member, Role.organiser).losses, contains('Book seats'));
    });
  });

  group('safety desk', () {
    testWidgets('a call from a member is there at once', (tester) async {
      final app = await pumpScreen(tester, const SafetyDeskScreen(), as: _member);
      final call = app
          .read(incidentsProvider.notifier)
          .raise(
            kind: IncidentKind.sos,
            lat: 30.3,
            lng: 79.5,
            note: 'Twisted ankle below the camp.',
          );
      app.handTo(_admin);
      await letSettle(tester);
      expect(app.read(deskIncidentsProvider).map((i) => i.id), contains(call.id));
      expect(find.text('Ananya Deshmukh'), findsWidgets);
      await _tap(tester, find.text('Ananya Deshmukh').last);
      expect(pushed, [Routes.incident(call.id)]);
    });

    test('a real call stands before a drill, and both before one that is seen', () {
      Incident call(String id, {bool drill = false, bool seen = false, int ago = 1}) => Incident(
        id: id,
        kind: IncidentKind.sos,
        severity: Severity.critical,
        status: seen ? IncidentStatus.acknowledged : IncidentStatus.raised,
        reporterId: 'u',
        reporterName: 'U',
        createdAt: testNow.subtract(Duration(minutes: ago)),
        isDrill: drill,
      );
      final order = [
        call('seen', seen: true, ago: 90),
        call('drill', drill: true, ago: 60),
        call('new'),
        call('old', ago: 30),
      ]..sort(byDeskOrder);
      expect([for (final incident in order) incident.id], ['old', 'new', 'drill', 'seen']);
    });

    testWidgets('a number to call says whose it is', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, const SafetyDeskScreen(), as: _admin, size: const Size(390, 5000));
      expect(find.bySemanticsLabel(RegExp(r'^Call .+ on 112$')), findsOneWidget);
      expect(find.bySemanticsLabel('112'), findsNothing);
      semantics.dispose();
    });

    test('time runs in minutes, then in hours, then in days, and never looks like a clock', () {
      expect(runningTime(const Duration(minutes: 26, seconds: 4)), '26 min');
      expect(runningTime(const Duration(seconds: 45)), 'under 1 min');
      expect(runningTime(const Duration(hours: 3, minutes: 12)), '3 h 12 min');
      expect(runningTime(const Duration(days: 2, hours: 5)), '2 days');
      expect(runningTime(const Duration(seconds: -5)), 'under 1 min');
    });
  });

  group('campfire posts', () {
    testWidgets('one that is taken down goes, comes back, and its author learns why', (
      tester,
    ) async {
      final app = await pumpScreen(tester, const ModerationScreen(), as: _admin);
      final post = app.read(reportedPostsProvider).first;
      bool inFeed() => app.read(feedProvider).any((other) => other.id == post.id);
      expect(inFeed(), isTrue);
      await _tap(tester, _button('Take it down').first);
      await _tap(tester, find.text('Selling something, or a scam'));
      await _tap(tester, _button('Take it down').last, 3);
      expect(inFeed(), isFalse);

      app.handTo(post.authorId);
      final notice = app.read(myNoticesProvider).first;
      expect(notice.body, contains('Selling something, or a scam'));
      for (final by in post.reports.keys) {
        final name = app.read(userByIdProvider(by))!.name;
        expect('${notice.title} ${notice.body}', isNot(contains(name)));
      }

      app.handTo(_admin);
      await _tap(tester, find.textContaining('Taken down, '));
      expect(find.text('Selling something, or a scam'), findsWidgets);
      expect(
        find.text('Taken down by ${app.read(userByIdProvider(_admin))!.name}, just now'),
        findsOneWidget,
      );
      await _tap(tester, _button('Bring it back').first, 3);
      expect(inFeed(), isTrue);
    });

    testWidgets('one that is leaving does not get stuck when the list changes', (tester) async {
      final app = await pumpScreen(tester, const ModerationScreen(), as: _admin);
      final posts = app.read(reportedPostsProvider);
      final down = app.read(hiddenPostsProvider).length;
      await _tap(tester, _button('Take it down').first);
      await _tap(tester, find.text('Selling something, or a scam'));
      await tester.tap(_button('Take it down').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
      await tester.pump();
      await _tap(tester, find.text('Taken down, ${down + 1}'));
      expect(find.byType(ReportedPost), findsNWidgets(down + 1));
      await _tap(tester, find.text('Reported, ${posts.length - 1}'));
      expect(find.byType(ReportedPost), findsNWidgets(posts.length - 1));
    });

    testWidgets('keeping the last one clears the page', (tester) async {
      final app = await pumpScreen(tester, const ModerationScreen(), as: _admin);
      while (app.read(reportedPostsProvider).isNotEmpty) {
        await _tap(tester, _button('Keep it').first, 3);
      }
      expect(find.text('Nothing is reported'), findsOneWidget);
    });
  });

  group('messages', () {
    testWidgets('reach the caps they were written for and nobody else', (tester) async {
      final app = await pumpScreen(tester, const BroadcastScreen(), as: _admin);
      expect(tester.widget<SunButton>(_button('Send to 40 people')).onPressed, isNull);
      await tester.tap(find.bySemanticsLabel(RegExp('^Members')));
      await tester.pump();
      final members = app.read(usersProvider).where((user) => user.role == Role.member).length;
      await tester.enterText(find.byType(TextFormField).first, 'Snow on Kedarkantha');
      await tester.enterText(find.byType(TextFormField).last, 'Bring microspikes.');
      await letSettle(tester);
      expect(find.text('On a member’s home'), findsOneWidget);
      await _tap(tester, _button('Send to $members people'), 7);

      // It now stands among the ones that are up.
      expect(find.text('To members, just now'), findsOneWidget);
      expect(app.lastLine, 'Published “Snow on Kedarkantha”');
      bool sees() =>
          app.read(activeAnnouncementsProvider).any((a) => a.title == 'Snow on Kedarkantha');
      app.handTo(_member);
      expect(sees(), isTrue);
      expect(app.read(myNoticesProvider).first.title, 'Snow on Kedarkantha');
      app.handTo(_explorer);
      expect(sees(), isFalse);
      expect(
        app.read(myNoticesProvider).map((n) => n.title),
        isNot(contains('Snow on Kedarkantha')),
      );

      app.handTo(_admin);
      await _tap(tester, _button('Withdraw').first, 3);
      app.handTo(_member);
      expect(sees(), isFalse);
    });

    testWidgets('a second press while the runner is out sends nothing twice', (tester) async {
      final app = await pumpScreen(tester, const BroadcastScreen(), as: _admin);
      final before = app.read(announcementsProvider).length;
      await _tap(tester, find.text('In an emergency'));
      final send = _button('Send to 40 people');
      await tester.tap(send);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(send, warnIfMissed: false);
      await letSettle(tester, 6);
      expect(app.read(announcementsProvider), hasLength(before + 1));
    });

    testWidgets('leaving while the runner is out is fine', (tester) async {
      final app = await pumpScreen(tester, const BroadcastScreen(), as: _admin);
      await _tap(tester, find.text('In an emergency'));
      await tester.tap(_button('Send to 40 people'));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
      expect(app.lastLine, 'Published “In an emergency”');
    });

    testWidgets('a half-written one waits for whoever goes to check something', (tester) async {
      final app = await WholeApp.start(tester, as: _admin);
      Future<void> open() async {
        app.router.push(Routes.broadcast).ignore();
        await letSettle(tester);
      }

      await app.go(Routes.home);
      await open();
      await tester.tap(find.bySemanticsLabel(RegExp('^Members')));
      await tester.pump();
      await _tap(tester, find.text('Alert'));
      await tester.enterText(find.byType(TextFormField).first, 'Snow on Kedarkantha');
      await tester.enterText(find.byType(TextFormField).last, 'Bring micro');
      await tester.binding.handlePopRoute();
      await letSettle(tester);
      expect(find.byType(BroadcastScreen), findsNothing);

      await open();
      expect(find.text('To members'), findsOneWidget);
      expect(tester.widget<PickChip>(find.widgetWithText(PickChip, 'Alert')).picked, isTrue);
      List<String> typed() => [
        for (final field in tester.widgetList<TextFormField>(find.byType(TextFormField)))
          field.controller!.text,
      ];
      expect(typed(), ['Snow on Kedarkantha', 'Bring micro']);

      // Once it is on its way there is nothing left to come back to.
      await tester.tap(
        find.byWidgetPredicate((w) => w is SunButton && w.label.startsWith('Send to')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.binding.handlePopRoute();
      await letSettle(tester);
      await open();
      expect(typed(), ['', '']);
      expect(find.text('To everyone'), findsOneWidget);
    });

    testWidgets('old words can be used again', (tester) async {
      final app = await pumpScreen(tester, const BroadcastScreen(), as: _admin);
      final old = app.read(announcementsProvider).first;
      await _tap(tester, find.text('Showing, 1'));
      await _tap(tester, _button('Withdraw'), 3);
      await _tap(tester, find.text(old.title));
      final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
      expect(fields.first.controller!.text, old.title);
      expect(fields.last.controller!.text, old.body);
      expect(app.read(activeAnnouncementsProvider), isEmpty);
    });

    test('tapping stones narrows everyone down and opens up again', () {
      expect(audienceAfter(const {}, Role.leader), {Role.leader});
      expect(audienceAfter({Role.leader}, Role.leader), isEmpty);
      expect(
        audienceAfter({Role.explorer, Role.member, Role.leader, Role.organiser}, Role.admin),
        isEmpty,
      );
      expect(audienceWords(const {}), 'everyone');
      expect(audienceWords({Role.leader, Role.member}), 'members and trek leaders');
      expect(
        audienceWords({Role.admin, Role.leader, Role.member}),
        'members, trek leaders and admins',
      );
    });

    test('every month has something to start from that fits the form', () {
      for (var month = 1; month <= 12; month++) {
        for (final point in startingPoints(month)) {
          expect(point.title.length, lessThanOrEqualTo(60));
          expect(point.body.length, lessThanOrEqualTo(360), reason: point.title);
        }
      }
      expect(startingPoints(1).first.title, 'Avalanche');
      expect(startingPoints(7).map((p) => p.title), containsAll(['Flash flood', 'Leeches']));
      expect(startingPoints(1).map((p) => p.title), isNot(contains('Leeches')));
    });
  });

  group('controls', () {
    testWidgets('closing booking asks for a slide and then holds', (tester) async {
      final app = await pumpScreen(tester, const ControlsScreen(), as: _admin);
      await _tap(tester, find.byType(Switch).first);
      expect(app.read(flagsProvider).bookingOpen, isTrue);
      await _slide(tester);
      expect(app.read(flagsProvider).bookingOpen, isFalse);
      expect(find.text('Kabir Menon, just now'), findsOneWidget);

      app.handTo(_member);
      expect(() => _book(app), _refuses(Refusal.switchedOff));

      // Back to the ordinary takes one tap.
      app.handTo(_admin);
      await _tap(tester, find.byType(Switch).first);
      expect(app.read(flagsProvider).bookingOpen, isTrue);
      app.handTo(_member);
      expect(_book(app).isCancelled, isFalse);
    });

    testWidgets('walking away from the slide changes nothing', (tester) async {
      final app = await pumpScreen(tester, const ControlsScreen(), as: _admin);
      await _tap(tester, find.byType(Switch).at(1));
      await tester.tapAt(const Offset(200, 20));
      await letSettle(tester);
      expect(app.read(flagsProvider), const AppFlags());
    });

    testWidgets('a closed campfire and closed doors', (tester) async {
      final app = await pumpScreen(tester, const ControlsScreen(), as: _admin);
      for (final at in [1, 2]) {
        await _tap(tester, find.byType(Switch).at(at));
        await _slide(tester);
      }
      app.handTo(_member);
      expect(
        () => app.read(postsProvider.notifier).add(text: 'Anyone for Triund?'),
        _refuses(Refusal.switchedOff),
      );
      expect(
        () => app.read(sessionProvider.notifier).signInWithPhone('9812345670', 'New Person'),
        _refuses(Refusal.switchedOff),
      );
    });

    testWidgets('a drill marks every call, and can be ended from the top', (tester) async {
      final app = await pumpScreen(tester, const ControlsScreen(), as: _admin);
      bool raisesDrill(String by) {
        app.handTo(by);
        final call = app.read(incidentsProvider.notifier).raise(kind: IncidentKind.injury);
        app.handTo(_admin);
        return call.isDrill;
      }

      await _tap(tester, find.byType(Switch).last);
      await _slide(tester);
      expect(raisesDrill(_member), isTrue);
      await tester.pump();
      await _tap(tester, _button('End the drill'));
      expect(app.read(flagsProvider).sosDrill, isFalse);
      expect(raisesDrill(_member), isFalse);
    });

    test('the store knows who flipped every flag', () {
      final app = ProviderContainer.test(
        overrides: [
          clockProvider.overrideWithValue(() => testNow),
          jsonStoreProvider.overrideWithValue(MemoryJsonStore()),
        ],
      )..handTo(_admin);
      for (final flag in PlatformFlag.values) {
        app.read(flagsProvider.notifier).set(flag.flip(app.read(flagsProvider)));
        expect(flag.isUsual(app.read(flagsProvider)), isFalse);
        final flip = app.read(flagsProvider).flips[flag.flag];
        expect(flip, (byId: _admin, at: testNow), reason: flag.name);
      }
    });

    testWidgets('a paused trek leaves the list and comes back', (tester) async {
      final app = await pumpScreen(tester, const ControlsScreen(), as: _admin);
      await _tap(tester, find.text('Treks'));
      final trek = listedTreks(app.read(treksProvider)).first;
      bool listed() => app.read(liveTreksProvider).any((other) => other.id == trek.id);
      await _tap(tester, find.byType(Switch).first);
      expect(listed(), isTrue);
      await _tap(tester, _button('Pause it'));
      expect(listed(), isFalse);
      expect(app.lastLine, 'Paused ${trek.name}');
      await _tap(tester, find.byType(Switch).first);
      expect(listed(), isTrue);
      expect(app.lastLine, 'Resumed ${trek.name}');
    });

    test('only treks that have been through approval can be paused', () {
      final app = ProviderContainer.test(
        overrides: [
          clockProvider.overrideWithValue(() => testNow),
          jsonStoreProvider.overrideWithValue(MemoryJsonStore()),
        ],
      )..handTo(_admin);
      final all = app.read(treksProvider);
      final waiting = all.firstWhere((trek) => trek.status == TrekStatus.inReview);
      expect(listedTreks(all), isNot(contains(waiting)));
      final last = listedTreks(all).last;
      expect(listedTreks(all, first: {last.id}).first, last);
      expect(listedTreks(all, typed: 'goecha').single.id, 'goechala');
    });
  });

  group('the record', () {
    testWidgets('can be searched and narrowed to a person', (tester) async {
      final app = await pumpScreen(tester, const AuditScreen(), as: _admin);
      final all = app.read(auditProvider).length;
      await tester.enterText(find.byType(TextField), 'pankaj');
      await letSettle(tester);
      expect(find.text('2 of $all lines'), findsOneWidget);
      expect(find.text('Suspended Pankaj Mehra'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'yak festival');
      await letSettle(tester);
      await _tap(tester, _button('Show everything'));
      await _tap(tester, find.text('Anyone'));
      await _tap(tester, find.text('Meera Negi').last);
      expect(find.text('Suspended Pankaj Mehra'), findsNothing);
      expect(find.textContaining('Put Stanzin Dolma in charge'), findsWidgets);
    });

    testWidgets('a line leads to whoever did it', (tester) async {
      await pumpScreen(tester, const AuditScreen(), as: _admin);
      await _tap(tester, find.text('Suspended Pankaj Mehra'));
      expect(pushed, [Routes.person(_admin)]);
    });

    test('the marker finds every place, in order and without overlap', () {
      List<String> marked(String text, String find) => [
        for (final mark in marksIn(text, find)) mark.textInside(text),
      ];
      expect(marked('Put Stanzin in charge', 'CHARGE stan'), ['Stan', 'charge']);
      expect(marked('banana', 'ana nan'), ['anan']);
      expect(marked('Put Stanzin in charge', '  '), isEmpty);
    });

    test('a role and a person do not get in each other’s way', () {
      const filter = RecordFilter(role: Role.organiser);
      expect(filter.withActor('u-kabir').role, isNull);
      expect(filter.withActor('u-kabir').withRole(Role.admin).actorId, isNull);
    });

    test('days are called what people call them', () {
      expect(dayName(DateTime(2027, 1, 9, 23), DateTime(2027, 1, 9)), 'Today');
      expect(dayName(DateTime(2027, 1, 8, 1), DateTime(2027, 1, 9)), 'Yesterday');
      expect(dayName(DateTime(2027, 1, 2), DateTime(2027, 1, 9)), 'Sat, 2 Jan');
      expect(dayName(DateTime(2026, 12, 31), DateTime(2027, 1, 9)), '31 Dec 2026');
    });
  });

  group('every screen', () {
    const screens = <(String, Widget, String?)>[
      ('overview', AdminOverviewScreen(), Routes.home),
      ('approvals', ApprovalsScreen(), Routes.approvals),
      ('safety desk', SafetyDeskScreen(), Routes.safety),
      ('people', PeopleScreen(), Routes.people),
      ('person', PersonScreen(userId: 'u-stanzin'), null),
      ('somebody who is gone', PersonScreen(userId: 'u-nobody'), null),
      ('moderation', ModerationScreen(), null),
      ('broadcast', BroadcastScreen(), null),
      ('controls', ControlsScreen(), null),
      ('record', AuditScreen(), null),
    ];

    Future<void> walk(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        final page = find.byType(Scrollable).hitTestable();
        if (page.evaluate().isEmpty) return;
        await tester.drag(page.last, const Offset(0, -400), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 600));
      }
    }

    for (final (name, screen, tab) in screens) {
      testWidgets('$name, in the dark', (tester) async {
        await pumpScreen(tester, screen, as: _admin, tab: tab, dark: true);
        await walk(tester);
      });
      testWidgets('$name, on a small phone with large text and no motion', (tester) async {
        await pumpScreen(
          tester,
          screen,
          as: _admin,
          tab: tab,
          size: const Size(320, 640),
          textScale: 1.6,
          still: true,
        );
        await walk(tester);
      });
      testWidgets('$name, with nothing in it', (tester) async {
        await pumpScreen(
          tester,
          screen,
          as: _admin,
          tab: tab,
          size: const Size(320, 640),
          textScale: 1.6,
          overrides: [
            pendingApprovalsProvider.overrideWithValue(const []),
            visibleIncidentsProvider.overrideWithValue(const []),
            reportedPostsProvider.overrideWithValue(const []),
            hiddenPostsProvider.overrideWithValue(const []),
            trailBatchesProvider.overrideWithValue(const []),
            auditProvider.overrideWith(_NoRecord.new),
            announcementsProvider.overrideWith(_NoMessages.new),
          ],
        );
        await walk(tester);
      });
    }

    testWidgets('announcements that were all withdrawn', (tester) async {
      await pumpScreen(
        tester,
        const BroadcastScreen(),
        as: _admin,
        overrides: [announcementsProvider.overrideWith(_NoMessages.new)],
      );
      await _tap(tester, find.text('Showing'));
      expect(find.text('No banner is up'), findsOneWidget);
      await _tap(tester, _button('Write one'));
      expect(find.text('To everyone'), findsOneWidget);
    });

    testWidgets('sending without motion', (tester) async {
      final app = await pumpScreen(tester, const BroadcastScreen(), as: _admin, still: true);
      await _tap(tester, find.text('In an emergency'));
      await _tap(tester, _button('Send to 40 people'));
      expect(app.lastLine, 'Published “In an emergency”');
      expect(find.text('To everyone, just now'), findsOneWidget);
    });
  });
}

/// One seat for Ananya on the first batch that still has room and does not
/// collide with a trip of hers.
Booking _book(ProviderContainer app) {
  final mine = app.read(myTripsProvider);
  final batch = app.read(batchesProvider).firstWhere((batch) {
    final open = app.read(openBatchesForProvider(batch.trekId)).any((b) => b.id == batch.id);
    final clashes = mine.any(
      (trip) =>
          !batch.start.isAfter(trip.batch.start.plusDays(trip.batch.days)) &&
          !trip.batch.start.isAfter(batch.start.plusDays(batch.days)),
    );
    return open && !clashes && app.read(seatsLeftProvider(batch.id)) > 0;
  });
  return app
      .read(bookingsProvider.notifier)
      .book(
        batchId: batch.id,
        people: const [Participant(name: 'Ananya Deshmukh', age: 28, isSelf: true)],
      );
}

class _NoRecord extends AuditNotifier {
  @override
  List<AuditEntry> build() => const [];
}

class _NoMessages extends AnnouncementsNotifier {
  @override
  List<Announcement> build() => const [];
}
