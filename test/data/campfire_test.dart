import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/audit.dart';
import 'package:trekperience/data/store/notices.dart';
import 'package:trekperience/data/store/posts.dart';
import 'package:trekperience/data/store/reviews.dart';
import 'package:trekperience/data/store/room.dart';
import 'package:trekperience/data/store/settings.dart';
import 'package:trekperience/data/store/trail_reports.dart';
import 'package:trekperience/data/store/treks.dart';
import 'package:trekperience/data/store/users.dart';

import 'phone.dart';

void main() {
  late Phone phone;
  late PostsNotifier posts;
  setUp(() {
    phone = Phone();
    posts = phone.read(postsProvider.notifier);
  });

  Post now(Post post) => phone.read(postsProvider).firstWhere((other) => other.id == post.id);

  group('posts', () {
    test('go to the top of the fire and come back down with their XP', () {
      phone.as(DemoAccounts.member);
      final xp = phone.read(currentUserProvider)!.xp;
      final post = posts.add(text: '  First light on the ridge. ');
      expect(phone.read(feedProvider).first.id, post.id);
      expect(post.text, 'First light on the ridge.');
      expect(phone.read(currentUserProvider)!.xp, xp + Xp.post);

      phone.as(DemoAccounts.leader);
      expect(() => posts.remove(post.id), refuses(Refusal.notYours));
      phone.as(DemoAccounts.member);
      posts.remove(post.id);
      expect(phone.read(feedProvider).map((p) => p.id), isNot(contains(post.id)));
      expect(phone.read(currentUserProvider)!.xp, xp);
      expect(() => posts.add(text: ' '), refuses(Refusal.invalid));
    });

    test('shabash can be given once and taken back, by explorers too', () {
      phone.as(DemoAccounts.member);
      final post = posts.add(text: 'Hello');
      phone.as(DemoAccounts.explorer);
      posts.toggleShabash(post.id);
      expect(now(post).shabashCount, 1);
      posts.toggleShabash(post.id);
      expect(now(post).shabashCount, 0);
    });

    test('a reply reaches the author', () {
      phone.as(DemoAccounts.member);
      final post = posts.add(kind: PostKind.question, text: 'Snow on the pass?');
      posts.comment(post.id, 'Anyone?');
      phone.as(DemoAccounts.leader);
      posts.comment(post.id, 'Knee deep.');
      expect(now(post).comments.map((comment) => comment.text), ['Anyone?', 'Knee deep.']);
      phone.as(DemoAccounts.member);
      final notice = phone.read(myNoticesProvider).first;
      expect((notice.title, notice.body), ('Stanzin replied to you', 'Knee deep.'));
      expect(notice.route, '/post/${post.id}');
    });

    test('stop while the fire is out', () {
      phone.as(DemoAccounts.member);
      final post = posts.add(text: 'Hello');
      phone.as(DemoAccounts.admin);
      phone.read(flagsProvider.notifier).set(const AppFlags(campfireOpen: false));
      phone.as(DemoAccounts.leader);
      expect(() => posts.add(text: 'Hi'), refuses(Refusal.switchedOff));
      expect(() => posts.comment(post.id, 'Hi'), refuses(Refusal.switchedOff));
    });
  });

  group('moderation', () {
    test('a reported post waits for an admin, who can take it down', () {
      phone.as(DemoAccounts.member);
      final post = posts.add(text: 'Cheap permits, call me');
      expect(() => posts.report(post.id, 'Spam'), refuses(Refusal.invalid));
      phone.as(DemoAccounts.leader);
      posts.report(post.id, 'Spam');
      posts.report(post.id, 'Selling permits');
      expect(now(post).reports, {DemoAccounts.leader: 'Selling permits'});

      phone.as(DemoAccounts.admin);
      expect(phone.read(reportedPostsProvider).map((p) => p.id), contains(post.id));
      expect(phone.read(myNoticesProvider).first.title, 'A post was reported');
      posts.hide(post.id, 'Permits are free.');
      expect(phone.read(auditProvider).first.text, endsWith(': Permits are free.'));
      expect(phone.read(reportedPostsProvider).map((p) => p.id), isNot(contains(post.id)));
      expect(phone.read(hiddenPostsProvider).map((p) => p.id), contains(post.id));
      expect(phone.read(feedProvider).map((p) => p.id), isNot(contains(post.id)));
      final takedown = phone.read(postByIdProvider(post.id))!.takedown!;
      expect(
        (takedown.reason, takedown.byId, takedown.at),
        ('Permits are free.', DemoAccounts.admin, phone.now),
      );

      phone.as(DemoAccounts.leader);
      expect(phone.read(postByIdProvider(post.id)), isNull);
      expect(() => posts.comment(post.id, 'Hi'), refuses(Refusal.notFound));
      phone.as(DemoAccounts.member);
      expect(phone.read(postByIdProvider(post.id))!.hidden, isTrue);
      expect(phone.read(myNoticesProvider).first.body, 'Permits are free.');
    });

    test('putting a post back settles its reports', () {
      phone.as(DemoAccounts.member);
      final post = posts.add(text: 'Strong words');
      phone.as(DemoAccounts.leader);
      posts.report(post.id, 'Rude');
      phone.as(DemoAccounts.admin);
      posts.restore(post.id);
      expect(now(post).reports, isEmpty);
      posts.hide(post.id);
      posts.restore(post.id);
      expect(now(post).hidden, isFalse);
      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider).first.title, 'Your post is back');
    });
  });

  group('buddy plans', () {
    BuddyPlan plan({int seats = 2, int inDays = 5, String from = 'Pune'}) =>
        BuddyPlan(fromCity: from, date: phone.now.plusDays(inDays), seats: seats, mode: 'Train');

    test('fill up seat by seat and empty again', () {
      phone.as(DemoAccounts.member);
      final post = posts.add(kind: PostKind.buddy, text: 'Two seats', buddy: plan());
      expect(() => posts.joinBuddy(post.id), refuses(Refusal.invalid));
      phone.join('Zara Ansari');
      posts.joinBuddy(post.id);
      posts.joinBuddy(post.id);
      expect(now(post).buddy!.seatsLeft, 1);
      phone.join('Imran Sheikh');
      posts.joinBuddy(post.id);
      phone.join('Too Late');
      expect(() => posts.joinBuddy(post.id), refuses(Refusal.soldOut));
      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider).first.title, 'Imran is coming with you');

      phone.as(now(post).buddy!.joined.first);
      posts.leaveBuddy(post.id);
      expect(now(post).buddy!.seatsLeft, 1);
      phone.now = phone.now.plusDays(6);
      phone.join('Much Too Late');
      expect(() => posts.joinBuddy(post.id), refuses(Refusal.tooLate));
    });

    test('need a city, a date ahead and a seat, and only buddy posts have one', () {
      phone.as(DemoAccounts.member);
      for (final wrong in [plan(seats: 0), plan(inDays: -1), plan(from: ' '), null]) {
        expect(
          () => posts.add(kind: PostKind.buddy, text: 'Come along', buddy: wrong),
          refuses(Refusal.invalid),
        );
      }
      expect(() => posts.add(text: 'A story', buddy: plan()), refuses(Refusal.invalid));
      final story = posts.add(text: 'A story');
      phone.join('Zara Ansari');
      expect(() => posts.joinBuddy(story.id), refuses(Refusal.invalid));
    });
  });

  test('a trail report is verified by a leader, never by its author', () {
    final reports = phone.read(trailReportsProvider.notifier);
    phone.as(DemoAccounts.member);
    final report = reports.add(trekId: 'ridge', condition: TrailCondition.ice, text: 'Ice at 3 km');
    TrailReport current() => phone.read(trailReportsForProvider('ridge')).last;
    expect(report.verified, isFalse);
    expect(() => reports.confirm(report.id), refuses(Refusal.invalid));
    phone.join('Zara Ansari');
    reports.confirm(report.id);
    expect(current().verified, isFalse);
    phone.as(DemoAccounts.leader);
    reports.confirm(report.id);
    expect(current().verified, isTrue);
    expect(current().confirmedBy, hasLength(2));
    final own = reports.add(trekId: 'ridge', condition: TrailCondition.clear, text: 'Dry now');
    expect(own.verified, isTrue);
  });

  test('reviews move the rating, one per person', () {
    final trek = phone.listTrek();
    final reviews = phone.read(reviewsProvider.notifier);
    Trek current() => phone.read(trekByIdProvider(trek.id))!;
    expect(current().ratingCount, 0);

    phone.join('Zara Ansari');
    final xp = phone.read(currentUserProvider)!.xp;
    reviews.add(trekId: trek.id, rating: 5, text: 'Lovely');
    phone.join('Imran Sheikh');
    reviews.add(trekId: trek.id, rating: 2, text: 'Crowded');
    expect((current().rating, current().ratingCount), (3.5, 2));
    final before = phone.read(currentUserProvider)!.xp;
    reviews.add(trekId: trek.id, rating: 4, text: 'Better on a weekday');
    expect((current().rating, current().ratingCount), (4.5, 2));
    expect(phone.read(currentUserProvider)!.xp, before);
    expect(before, xp + Xp.review);
    expect(phone.read(reviewsForProvider(trek.id)).first.text, 'Better on a weekday');
    for (final stars in [0, 6]) {
      expect(() => reviews.add(trekId: trek.id, rating: stars, text: ''), refuses(Refusal.invalid));
    }
  });

  group('the batch room', () {
    test('is for people on the batch; an admin may look in', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      phone.as(DemoAccounts.member);
      phone.book(batch);
      final room = phone.read(roomProvider(batch.id).notifier);
      final message = room.send('What time is the jeep?');
      expect(phone.read(roomProvider(batch.id)), [message]);
      expect(() => room.pin(message.id), isDenied);

      for (final id in [leader.id, DemoAccounts.organiser]) {
        phone.as(id);
        room.send('Six sharp.');
      }
      phone.as(DemoAccounts.admin);
      expect(phone.read(roomProvider(batch.id)), hasLength(3));
      expect(() => room.send('Hi'), refuses(Refusal.notYours));
      phone.join('Zara Ansari');
      expect(phone.read(roomProvider(batch.id)), isEmpty);
      expect(() => room.send('Hi'), refuses(Refusal.notYours));
    });

    test('a pinned note reaches everyone booked, once', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      phone.as(DemoAccounts.member);
      phone.book(batch);
      phone.as(leader.id);
      final room = phone.read(roomProvider(batch.id).notifier);
      final message = room.send('Carry cash, no ATM after the bridge.');
      room.pin(message.id);
      expect(phone.read(roomProvider(batch.id)).single.pinned, isTrue);

      phone.as(DemoAccounts.member);
      final notice = phone.read(myNoticesProvider).first;
      expect(notice.title, 'Test Ridge: a note from Bikram');
      final count = phone.read(myNoticesProvider).length;
      phone.as(leader.id);
      room.pin(message.id);
      expect(phone.read(roomProvider(batch.id)).single.pinned, isFalse);
      phone.as(DemoAccounts.member);
      expect(phone.read(myNoticesProvider), hasLength(count));
    });

    test('a new plan takes the place of the old one', () {
      final leader = phone.join('Bikram Rai', role: Role.leader);
      final batch = phone.openBatch(leaderId: leader.id);
      phone.as(leader.id);
      final room = phone.read(roomProvider(batch.id).notifier);
      final rules = room.sendPinned('No plastic on the trail.');
      final monday = room.sendPinned('We walk at 6.');
      final tuesday = room.sendPinned('We walk at 7.', insteadOf: [monday.id]);
      expect(tuesday.pinned, isTrue);
      expect(
        [
          for (final message in phone.read(roomProvider(batch.id)))
            if (message.pinned) message.id,
        ],
        [rules.id, tuesday.id],
      );

      phone.as(DemoAccounts.member);
      phone.book(batch);
      expect(() => room.sendPinned('Me too'), isDenied);
      expect(phone.read(roomProvider(batch.id)), hasLength(3));
    });
  });

  group('banners and notices', () {
    test('a banner shows to its audience until it is withdrawn', () {
      phone.as(DemoAccounts.admin);
      final announcements = phone.read(announcementsProvider.notifier);
      final item = announcements.publish(
        level: AdvisoryLevel.alert,
        title: 'Cloudburst warning',
        body: 'Stay in camp.',
        audience: const {Role.leader},
      );
      bool shown(String id) {
        phone.as(id);
        return phone.read(activeAnnouncementsProvider).any((other) => other.id == item.id);
      }

      expect(shown(DemoAccounts.leader), isTrue);
      expect(phone.read(activeAnnouncementsProvider).first.id, item.id);
      expect(phone.read(myNoticesProvider).first.title, 'Cloudburst warning');
      expect(shown(DemoAccounts.member), isFalse);
      phone.as(DemoAccounts.admin);
      announcements.withdraw(item.id);
      expect(shown(DemoAccounts.leader), isFalse);
    });

    test('a notice to a role is read by each person for themselves', () {
      phone.as(DemoAccounts.admin);
      phone
          .read(announcementsProvider.notifier)
          .publish(level: AdvisoryLevel.info, title: 'Hello', body: 'Namaste');
      phone.as(DemoAccounts.member);
      phone.read(noticesProvider.notifier).markAllRead();
      expect(phone.read(unreadCountProvider), 0);
      phone.as(DemoAccounts.leader);
      final unread = phone.read(unreadCountProvider);
      expect(unread, greaterThan(0));
      phone.read(noticesProvider.notifier).markRead(phone.read(myNoticesProvider).first.id);
      expect(phone.read(unreadCountProvider), unread - 1);
    });

    test('nobody sees what was said before they joined, or to someone else', () {
      phone.as(DemoAccounts.admin);
      phone
          .read(announcementsProvider.notifier)
          .publish(level: AdvisoryLevel.info, title: 'Old news', body: '');
      phone.now = phone.now.add(const Duration(hours: 1));
      phone.as(null);
      phone.join('Zara Ansari');
      final titles = phone.read(myNoticesProvider).map((notice) => notice.title);
      expect(titles, isNot(contains('Old news')));
      expect(titles, contains('Welcome, Zara'));
      phone.as(DemoAccounts.member);
      expect(
        phone.read(myNoticesProvider).map((notice) => notice.title),
        isNot(contains('Welcome, Zara')),
      );
    });
  });
}
