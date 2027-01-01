import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'people_filter.dart' show spoken;

/// What somebody is looking for in the record.
class RecordFilter {
  const RecordFilter({this.text = '', this.role, this.actorId});

  /// Words from a line, or the name of whoever it is about or by.
  final String text;
  final Role? role;
  final String? actorId;

  bool get isEmpty => text.trim().isEmpty && role == null && actorId == null;

  RecordFilter withText(String text) => RecordFilter(text: text, role: role, actorId: actorId);

  /// A role and a person from another one would never find anything, so
  /// choosing one lets go of the other.
  RecordFilter withRole(Role? role) => RecordFilter(text: text, role: role);

  RecordFilter withActor(String? id) => RecordFilter(text: text, actorId: id);

  /// The lines that match, in the order they came.
  List<AuditEntry> find(Iterable<AuditEntry> record) {
    final words = spoken(text).split(' ');
    return [
      for (final entry in record)
        if (role == null || entry.actorRole == role)
          if (actorId == null || entry.actorId == actorId)
            if (words.every(spoken('${entry.text} ${entry.actorName}').contains)) entry,
    ];
  }
}

/// Everybody who has done something, the busiest first.
List<({String id, String name, Role role, int lines})> actorsIn(Iterable<AuditEntry> record) {
  final found = <String, ({String id, String name, Role role, int lines})>{};
  for (final entry in record) {
    // The record is newest first, so this keeps the name and role they have
    // now.
    found.update(
      entry.actorId,
      (known) => (id: known.id, name: known.name, role: known.role, lines: known.lines + 1),
      ifAbsent: () => (id: entry.actorId, name: entry.actorName, role: entry.actorRole, lines: 1),
    );
  }
  return found.values.toList()..sort((a, b) {
    final byLines = b.lines.compareTo(a.lines);
    return byLines != 0 ? byLines : a.name.compareTo(b.name);
  });
}

/// "Today", "Yesterday", "Sat, 2 Jan", "14 Dec 2026".
String dayName(DateTime day, DateTime today) => switch (day.daysUntil(today)) {
  0 => 'Today',
  1 => 'Yesterday',
  _ => day.year == today.year ? Format.day(day) : Format.date(day),
};
