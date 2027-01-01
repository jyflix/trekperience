import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/common/tell_home.dart';
import 'package:trekperience/data/catalog/helplines_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  Trek trek(String id) => catalogTreks.firstWhere((trek) => trek.id == id);

  String plan(Trek trek, DateTime start, {Batch? batch, AppUser? leader, AppUser? organiser}) =>
      planForHome(
        trek,
        start: start,
        help: helplinesFor(helplines, trek.state, district: trek.district),
        batch: batch,
        leader: leader,
        organiser: organiser,
      );

  AppUser person(String name, {String phone = '+91 98100 12345', String? company}) => AppUser(
    id: name,
    name: name,
    phone: phone,
    city: 'Dehradun',
    role: Role.leader,
    joined: DateTime(2025),
    company: company,
  );

  final batch = Batch(
    id: 'b',
    trekId: 'brahmatal',
    organiserId: 'o',
    leaderId: 'l',
    start: DateTime(2027, 1, 30),
    days: 5,
    capacity: 12,
    priceInr: 9000,
    meetingPoint: 'Base office, Lohajung',
    reportAt: '11:00',
  );

  test('a day on their own: back today, and when to call', () {
    final words = plan(trek('triund'), DateTime(2027, 1, 9, 7, 10));
    expect(words, contains('today (Sat, 9 Jan)'));
    expect(words, contains('https://www.google.com/maps/search/?api=1&query='));
    final back = RegExp(r'back by (.+)\.').firstMatch(words)!.group(1)!;
    final call = RegExp(r'heard from me by (.+), call 112').firstMatch(words)!.group(1)!;
    expect(back, matches(r'^\d+:[03]0 [ap]m$'));
    expect(call, isNot(back));
    expect(words, isNot(contains('organiser')));
    expect(words, isNot(contains('sample')));
  });

  test('a trip with a group: where every night is, and the day to start worrying', () {
    final words = plan(
      trek('brahmatal'),
      batch.reportsAt,
      batch: batch,
      leader: person('Stanzin Dolma'),
      organiser: person('Meera Negi', company: 'Kedar Ridge Treks'),
    );
    expect(words, contains('30 Jan'));
    expect(words, contains('11:00 am'));
    expect(words, contains('Leader: Stanzin Dolma, +91 98100 12345'));
    expect(words, contains('Organiser: Meera Negi, Kedar Ridge Treks'));
    expect('night at'.allMatches(words), hasLength(4));
    // Five days from 30 January end on 3 February.
    expect(words, contains('Wed, 3 Feb: on the way back'));
    expect(words, contains('by noon on Thu, 4 Feb, call the organiser, then 112'));
  });

  test('nobody is sent a number that cannot ring, or a trip that is made up', () {
    final words = plan(
      trek('brahmatal'),
      batch.reportsAt,
      batch: batch,
      leader: person('Stanzin Dolma', phone: '+91 00000 00003'),
    );
    expect(words, isNot(contains('00000')));
    expect(words, contains('sample trip from the Trekperience demo'));
  });
}
