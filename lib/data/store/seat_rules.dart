import '../../domain/domain.dart';
import 'guard.dart';

/// The first of [people] who looks like somebody in [already], or like another
/// one of them. Null when all of them are different.
Participant? namesakeIn(Iterable<Participant> people, Iterable<Participant> already) {
  final seen = [...already];
  for (final person in people) {
    if (seen.any(person.isNamesakeOf)) return person;
    seen.add(person);
  }
  return null;
}

/// Refuses a seat without a name, and people under 18 without somebody grown up
/// on the same booking. An age of 0 is one that was never given.
void checkPeople(List<Participant> people) {
  if (people.isEmpty || people.any((person) => person.name.trim().isEmpty)) {
    throw const StoreRefusal(Refusal.invalid, 'Every seat needs a name.');
  }
  if (people.every((person) => person.age > 0 && person.age < adultAge)) {
    throw const StoreRefusal(
      Refusal.invalid,
      'Somebody who is 18 or older has to be on the same booking.',
    );
  }
}

/// Refuses a second seat for what is most likely the same person.
void checkNames(List<Participant> people, List<Participant> already) {
  final twice = namesakeIn(people, already);
  if (twice != null) {
    throw StoreRefusal(
      Refusal.clash,
      '${twice.name}, ${twice.age}, already has a seat on this batch.',
    );
  }
}
