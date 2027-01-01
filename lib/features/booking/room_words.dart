import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// Lines people in a batch send again and again, for where the trip is now.
/// Tapping one only fills it in, so that nobody tells twelve people by
/// accident that they are late.
List<String> quickReplies(Batch batch, DateTime now, {required bool runsIt}) {
  final days = now.daysUntil(batch.start);
  if (days > 1) {
    return runsIt
        ? const ['When does everyone reach?', 'Please bring your original photo ID']
        : const ['Anyone for a shared cab?', 'I reach the evening before', 'Noted, thank you'];
  }
  if (days == 1 || (days == 0 && now.isBefore(batch.reportsAt.add(const Duration(hours: 2))))) {
    return runsIt
        ? const [
            'We are at the meeting point',
            'Who is still on the way?',
            'We leave in 15 minutes',
          ]
        : const ['On my way', 'Reached the meeting point', 'Running late'];
  }
  if (!batch.isOver && batch.dayNumberOn(now) != null) {
    return runsIt
        ? const ['Tea is ready', 'We walk in ten minutes', 'Everyone is in camp']
        : const ['Reached camp', 'A little behind, I am fine'];
  }
  return const ['Thank you, everyone', 'I am sorting my photos', 'Who is in for the next one?'];
}

/// "6 days to go", "Today", "Day 2 of 5", "Walked in December".
String stageWords(Batch batch, DateTime today) {
  final days = today.daysUntil(batch.start);
  if (batch.status == BatchStatus.cancelled) return 'This batch was cancelled';
  if (days > 1) return '$days days to go';
  if (days == 1) return 'Starts tomorrow';
  if (days == 0) return batch.days == 1 ? 'Today' : 'Starts today';
  final number = batch.dayNumberOn(today);
  return number == null ? 'Back since ${Format.day(batch.end)}' : 'Day $number of ${batch.days}';
}

/// "Today", "Yesterday", "Wed, 6 Jan".
String dayWords(DateTime day, DateTime today) => switch (day.dateOnly.daysUntil(today)) {
  0 => 'Today',
  1 => 'Yesterday',
  _ when day.year != today.year => Format.date(day),
  _ => Format.day(day),
};

/// A message and how it sits among its neighbours.
class RoomLine {
  const RoomLine(this.message, {required this.opensDay, required this.opens, required this.closes});

  final RoomMessage message;

  /// The first of its day, so the day is written above it.
  final bool opensDay;

  /// The first and the last of a few by one person in a row.
  final bool opens;
  final bool closes;

  /// Messages by one person that came within this of each other belong
  /// together.
  static const _together = Duration(minutes: 20);

  static List<RoomLine> of(List<RoomMessage> messages) {
    bool follows(RoomMessage a, RoomMessage b) =>
        a.authorId == b.authorId && a.at.isSameDay(b.at) && b.at.difference(a.at) < _together;
    return [
      for (final (i, message) in messages.indexed)
        RoomLine(
          message,
          opensDay: i == 0 || !messages[i - 1].at.isSameDay(message.at),
          opens: i == 0 || !follows(messages[i - 1], message),
          closes: i == messages.length - 1 || !follows(message, messages[i + 1]),
        ),
    ];
  }
}
