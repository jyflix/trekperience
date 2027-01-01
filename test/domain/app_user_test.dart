import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import 'sample.dart';

void main() {
  test('Trail-ready takes all four steps', () {
    final blank = AppUser(id: 'u', name: 'Ishaan Rao', joined: DateTime(2026));
    expect(TrailReady.of(blank).done, 0);
    final profile = blank.copyWith(phone: '+91 98765 43210', city: 'Bengaluru');
    expect(TrailReady.of(profile).done, 1);
    final ready = profile.copyWith(
      emergency: const EmergencyContact(name: 'Asha', phone: '+91 98765 43211'),
      healthDeclared: true,
      idProof: 'Aadhaar',
      promisedOn: DateTime(2026, 5, 2),
    );
    expect(TrailReady.of(ready).complete, isTrue);
    expect(TrailReady.of(ready.copyWith(city: '  ')).complete, isFalse);
    expect(
      TrailReady.of(
        ready.copyWith(
          emergency: const EmergencyContact(name: 'Asha', phone: ''),
        ),
      ).emergency,
      isFalse,
    );
  });

  test('an ID alone does not make the promise, and a promise needs an ID', () {
    final user = AppUser(id: 'u', name: 'Ishaan Rao', joined: DateTime(2026));
    expect(TrailReady.of(user.copyWith(idProof: 'Aadhaar')).id, isFalse);
    expect(TrailReady.of(user.copyWith(promisedOn: DateTime(2026, 5, 2))).id, isFalse);
    final both = user.copyWith(idProof: 'Aadhaar', promisedOn: DateTime(2026, 5, 2));
    final read = AppUser.fromJson(both.toJson());
    expect(TrailReady.of(read).id, isTrue);
    expect(read.promisedOn, DateTime(2026, 5, 2));
  });

  test('saved before the promise was kept, a chosen ID still stands for it', () {
    final old = person().copyWith(idProof: 'Aadhaar').toJson()
      ..remove('hasPromised')
      ..remove('promisedOn');
    final user = AppUser.fromJson(old);
    expect(TrailReady.of(user).id, isTrue);
    // The day is not known, so none is made up, not even after saving again.
    expect(user.promisedOn, isNull);
    expect(TrailReady.of(AppUser.fromJson(user.toJson())).id, isTrue);
    expect(AppUser.fromJson({...old, 'idProof': null}).hasPromised, isFalse);
  });

  test('a blood group can be given and taken back', () {
    final known = person().copyWith(bloodGroup: () => 'O+');
    expect(known.copyWith(city: 'Pune').bloodGroup, 'O+');
    expect(known.copyWith(bloodGroup: () => null).bloodGroup, isNull);
  });

  test('initials work for one name, many names and none', () {
    String initials(String name) => person().copyWith(name: name).initials;
    expect(initials('Ananya Deshmukh'), 'AD');
    expect(initials('  Zara  Noor  Ansari '), 'ZA');
    expect(initials('Lalrinpuii'), 'L');
    expect(initials(''), '?');
  });

  test('an unreadable role gets the fewest permissions', () {
    final user = AppUser.fromJson({...person(role: Role.admin).toJson(), 'role': 'owner'});
    expect(user.role, Role.explorer);
  });
}
