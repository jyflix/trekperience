import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'batches.dart';
import 'moments.dart';
import 'people.dart';

/// The pinned note Ananya gets a notice about.
const pinnedNote =
    'Namaste all. I am leading this one. Walk five kilometres a day from today, '
    'and break your shoes in now, not on day one.';

DateTime pinnedNoteAt(Moments when) => when.at(1, 20, 20);

/// What the two groups Stanzin leads have been saying, oldest first.
List<RoomMessage> seedRooms(Moments when, SeedBatches batches) {
  final onTrail = batches.onTrail, next = batches.next;
  final lines = [
    (
      onTrail,
      DemoAccounts.leader,
      when.at(8, 19, 10),
      'Report at ${onTrail.meetingPoint} by ${Format.time(onTrail.reportsAt)}. Original photo '
          'ID, please, not a copy. Bags under ten kilos.',
      true,
    ),
    (
      onTrail,
      Cast.vikram,
      when.at(7, 9, 24),
      'Three of us get there the evening before. Is there a place to stay near '
          'the meeting point?',
      false,
    ),
    (
      onTrail,
      DemoAccounts.leader,
      when.at(7, 9, 41),
      'Yes. Tell them you are with Kedar Ridge and they will keep a room.',
      false,
    ),
    (onTrail, Cast.harpreet, when.at(5, 21, 5), 'Can I bring my own sleeping bag?', false),
    (
      onTrail,
      DemoAccounts.leader,
      when.at(5, 21, 30),
      'Please do. It saves a mule some work.',
      false,
    ),
    (
      onTrail,
      DemoAccounts.organiser,
      when.at(2, 18, 15),
      'Both vehicles are confirmed. Stanzin has the drivers’ numbers.',
      false,
    ),
    (
      onTrail,
      DemoAccounts.leader,
      when.at(0, 5, 40),
      'Tea is ready. We walk at seven. Everybody drinks a full bottle before '
          'we leave.',
      false,
    ),
    (next, DemoAccounts.leader, pinnedNoteAt(when), pinnedNote, true),
    (
      next,
      DemoAccounts.member,
      when.at(1, 20, 48),
      'Coming from Pune with my brother. Is anyone else reaching the evening '
          'before?',
      false,
    ),
    (next, Cast.imran, when.at(1, 21, 15), 'I am. We can share the jeep from the station.', false),
    (
      next,
      Cast.sneha,
      when.at(1, 22, 2),
      'Two of us as well. That makes five, so a full jeep.',
      false,
    ),
    (
      next,
      DemoAccounts.organiser,
      when.at(0, 8, 30),
      'We leave ${next.meetingPoint} soon after ${Format.time(next.reportsAt)}. Please do not '
          'be the person everyone waits for.',
      false,
    ),
  ];
  return [
    for (final (index, (batch, authorId, at, text, pinned)) in lines.indexed)
      RoomMessage(
        id: 'rm-${index + 1}',
        batchId: batch.id,
        authorId: authorId,
        text: text,
        at: at,
        pinned: pinned,
      ),
  ];
}
