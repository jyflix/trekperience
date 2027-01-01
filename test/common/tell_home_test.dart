import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/common/tell_home.dart';
import 'package:trekperience/data/catalog/helplines_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  Trek trek(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

  AppUser person(String name, {String phone = '+91 98100 12345', String? company}) => AppUser(
    id: name,
    name: name,
    phone: phone,
    city: 'Dehradun',
    role: Role.leader,
    joined: DateTime(2025),
    company: company,
  );

  String plan(
    Trek trek,
    DateTime start, {
    DateTime? now,
    Batch? batch,
    AppUser? walker,
    List<String> others = const [],
    AppUser? leader,
    AppUser? organiser,
  }) => planForHome(
    trek,
    start: start,
    now: now ?? start,
    help: helplinesFor(helplines, trek.state, district: trek.district),
    batch: batch,
    walker: walker ?? person('Ananya Deshmukh'),
    others: others,
    leader: leader,
    organiser: organiser,
  );

  Batch batchOn(Trek trek) => Batch(
    id: 'b',
    trekId: trek.id,
    organiserId: 'o',
    leaderId: 'l',
    start: DateTime(2027, 1, 30),
    days: trek.days,
    capacity: 12,
    priceInr: 9000,
    meetingPoint: 'Base office, ${trek.driveFrom ?? trek.base.name}',
    reportAt: '06:00',
  );

  group('a day on their own', () {
    test('back today, and when to call', () {
      final words = plan(trek('triund'), DateTime(2027, 1, 9, 7, 10));
      expect(words, contains('today (Sat, 9 Jan)'));
      expect(words, contains('Who: Ananya Deshmukh, +91 98100 12345'));
      expect(words, contains('https://www.google.com/maps/search/?api=1&query='));
      final back = RegExp(r'back by (.+)\.').firstMatch(words)!.group(1)!;
      final call = RegExp(r'heard from me by (.+), call').firstMatch(words)!.group(1)!;
      expect(back, matches(r'^\d+:[03]0 [ap]m$'));
      expect(call, isNot(back));
      expect(words, isNot(contains('organiser')));
      expect(words, isNot(contains('sample')));
    });

    test('an hour that falls on the next day says so', () {
      final words = plan(trek('triund'), DateTime(2027, 1, 9, 16, 10));
      expect(words, contains('back by 1:00 am on Sun, 10 Jan'));
      expect(words, contains('by 4:00 am on Sun, 10 Jan'));
    });

    test('a walk planned for tomorrow is not called today', () {
      final words = plan(
        trek('triund'),
        DateTime(2027, 1, 10, 6),
        now: DateTime(2027, 1, 9, 16, 10),
      );
      expect(words, contains('tomorrow (Sun, 10 Jan)'));
      expect(words, isNot(contains('today')));
    });

    test('is asked about when it would end in the dark', () {
      for (final trek in catalogTreks.where((trek) => trek.days == 1)) {
        expect(endsInTheDark(trek, DateTime(2027, 1, 9, 17)), isTrue, reason: trek.id);
        // What is offered instead has to end by daylight, in winter too.
        final start = startInTime(trek, DateTime(2027, 1, 10, 17));
        expect(start.hour, inInclusiveRange(4, 6), reason: trek.id);
        expect(endsInTheDark(trek, start), isFalse, reason: trek.id);
      }
      expect(endsInTheDark(trek('brahmatal'), DateTime(2027, 1, 9, 17)), isFalse);
    });
  });

  test('several days on their own begin at the trailhead, not on the road to it', () {
    for (final trek in catalogTreks.where((trek) => trek.days > 1)) {
      final start = DateTime(2027, 5, 3, 8);
      final words = plan(trek, start);
      final walking = trek.itinerary.skipWhile((day) => day.km == 0);
      expect(words, contains('Mon, 3 May: ${walking.first.title}'), reason: trek.id);
      for (final road in trek.itinerary.takeWhile((day) => day.km == 0)) {
        expect(words, isNot(contains(road.title)), reason: trek.id);
      }
      final last = start.plusDays(walking.length);
      final call = RegExp(r'by noon on \w+, (\d+) (\w+), call').firstMatch(words)!;
      expect(call.group(1), '${last.day}', reason: '${trek.id}: the morning after the last stage');
    }
  });

  test('a trip with a group: who, where every night is, and the day to start worrying', () {
    final brahmatal = trek('brahmatal');
    final batch = batchOn(brahmatal);
    final words = plan(
      brahmatal,
      batch.reportsAt,
      batch: batch,
      others: ['Tejas Deshmukh'],
      leader: person('Stanzin Dolma'),
      organiser: person('Meera Negi', company: 'Kedar Ridge Treks'),
    );
    expect(words, contains('Who: Ananya Deshmukh, +91 98100 12345, with Tejas Deshmukh'));
    expect(words, contains('We meet: Base office, Rishikesh, Sat, 30 Jan, 6:00 am'));
    expect(words, contains('Leader: Stanzin Dolma, +91 98100 12345'));
    expect(words, contains('Organiser: Meera Negi, Kedar Ridge Treks'));
    expect('night at'.allMatches(words), hasLength(4));
    // Five days from 30 January end on 3 February.
    expect(words, contains('Wed, 3 Feb: Brahmatal to Lohajung'));
    expect(words, contains('by noon on Thu, 4 Feb, call the organiser, then one of these'));
    expect(words, contains('Chamoli district control room: 01372-251437'));
  });

  test('a walk that comes out somewhere else says where', () {
    final elsewhere = {
      for (final trek in catalogTreks)
        if (plan(trek, DateTime(2027, 5, 3, 6)).contains('It ends somewhere else')) trek.id,
    };
    expect(elsewhere, {
      'hampta-pass',
      'pin-bhaba-pass',
      'kashmir-great-lakes',
      'markha-valley',
      'sandakphu',
      'dzukou-valley',
      'rajmachi',
      'gokarna-coast',
    });
    expect(plan(trek('rajmachi'), DateTime(2027, 1, 9, 6)), contains('at Kondivade'));
  });

  test('a number that rings from another state, wherever one is known', () {
    final onlyShort = <String>{};
    for (final trek in catalogTreks) {
      final words = plan(trek, DateTime(2027, 5, 3, 6));
      expect(words, contains('so say that I am in ${trek.state}'), reason: trek.id);
      final number = RegExp(
        r'control room[^:\n]*: ([\d -]+)$',
        multiLine: true,
        caseSensitive: false,
      ).firstMatch(words);
      if (number == null) {
        onlyShort.add(trek.state);
      } else {
        final digits = number.group(1)!.replaceAll(RegExp(r'\D'), '');
        expect(digits.length, greaterThanOrEqualTo(10), reason: trek.id);
      }
    }
    expect(onlyShort, {'Rajasthan'}, reason: 'the catalogue has no landline there');
    final himachal = plan(trek('triund'), DateTime(2027, 5, 3, 6));
    expect(himachal, contains('State control room of Himachal Pradesh: 0177-2628940'));
  });

  test('nobody is sent a number that cannot ring, or a trip that is made up', () {
    final brahmatal = trek('brahmatal');
    final batch = batchOn(brahmatal);
    final words = plan(
      brahmatal,
      batch.reportsAt,
      batch: batch,
      walker: person('Ananya Deshmukh', phone: '+91 00000 00002'),
      leader: person('Stanzin Dolma', phone: '+91 00000 00003'),
    );
    expect(words, isNot(contains('00000')));
    expect(words, contains('sample trip from the Trekperience demo'));
  });
}
