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
