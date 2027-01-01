import '../../domain/domain.dart';

/// Whom an admin is looking for.
class PeopleFilter {
  const PeopleFilter({this.text = '', this.role, this.city, this.suspended = false});

  /// Part of a name, a city, a company or a phone number.
  final String text;
  final Role? role;
  final String? city;

  /// Only the ones whose account is paused.
  final bool suspended;

  static const everyone = PeopleFilter();

  bool get isEmpty => text.trim().isEmpty && role == null && city == null && !suspended;

  PeopleFilter withText(String text) =>
      PeopleFilter(text: text, role: role, city: city, suspended: suspended);

  PeopleFilter withRole(Role? role) =>
      PeopleFilter(text: text, role: role, city: city, suspended: suspended);

  PeopleFilter withCity(String? city) =>
      PeopleFilter(text: text, role: role, city: city, suspended: suspended);

  PeopleFilter withSuspended(bool suspended) =>
      PeopleFilter(text: text, role: role, city: city, suspended: suspended);

  bool matches(AppUser user) =>
      (role == null || user.role == role) &&
      (city == null || user.city == city) &&
      (!suspended || user.suspended) &&
      _reads(user);

  bool _reads(AppUser user) {
    final typed = text.trim();
    if (typed.isEmpty) return true;
    if (!typed.contains(RegExp(r'[^\d\s+()-]'))) {
      final digits = typed.replaceAll(RegExp(r'\D'), '');
      return digits.isNotEmpty && user.phone.replaceAll(RegExp(r'\D'), '').contains(digits);
    }
    final page = spoken('${user.name} ${user.city} ${user.company ?? ''}').split(' ');
    return spoken(typed)
        .split(' ')
        .every(
          (word) =>
              page.any((other) => word.length < 3 ? other.startsWith(word) : other.contains(word)),
        );
  }

  /// The ones who match, by name.
  List<AppUser> find(Iterable<AppUser> people) =>
      people.where(matches).toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  bool operator ==(Object other) =>
      other is PeopleFilter &&
      other.text == text &&
      other.role == role &&
      other.city == city &&
      other.suspended == suspended;

  @override
  int get hashCode => Object.hash(text, role, city, suspended);
}

/// A name the way it sounds on the phone, where the admin will have heard it:
/// "Meenakshi" and "Minakshi", "Dsouza" and "D'Souza" are the same. For
/// comparing, never for showing.
String spoken(String text) {
  var s = text.toLowerCase().replaceAll(RegExp("['’.]"), '');
  s = s.replaceAll(RegExp(r'[^a-z0-9\u0900-\u097F]+'), ' ').trim();
  for (final (from, to) in const [('ee', 'i'), ('oo', 'u'), ('w', 'v'), ('ph', 'f'), ('q', 'k')]) {
    s = s.replaceAll(from, to);
  }
  return s.replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!);
}

/// Every city somebody lives in and how many do, by name.
Map<String, int> citiesOf(Iterable<AppUser> people) {
  final counts = <String, int>{};
  for (final user in people) {
    if (user.city.isNotEmpty) counts.update(user.city, (n) => n + 1, ifAbsent: () => 1);
  }
  return {for (final city in counts.keys.toList()..sort()) city: counts[city]!};
}
