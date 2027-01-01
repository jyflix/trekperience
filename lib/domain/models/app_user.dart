import '../json.dart';
import '../role.dart';

class EmergencyContact {
  const EmergencyContact({required this.name, required this.phone, this.relation = ''});

  final String name;
  final String phone;
  final String relation;

  Json toJson() => {'name': name, 'phone': phone, 'relation': relation};

  factory EmergencyContact.fromJson(Json j) =>
      EmergencyContact(name: j.text('name'), phone: j.text('phone'), relation: j.text('relation'));
}

enum Experience {
  first('First trek'),
  few('A few treks'),
  seasoned('Seasoned');

  const Experience(this.label);

  final String label;
}

/// What someone tells us about themselves. Zero means "not said yet", which
/// [ReadinessScore] treats as the cautious answer.
class Fitness {
  const Fitness({
    this.run5kMinutes,
    this.activeDays = 0,
    this.highestSleptM = 0,
    this.longestWalkKm = 0,
  });

  /// Null when they have never timed one.
  final int? run5kMinutes;

  /// Days a week with half an hour or more of exercise.
  final int activeDays;
  final int highestSleptM;
  final int longestWalkKm;

  Fitness copyWith({int? run5kMinutes, int? activeDays, int? highestSleptM, int? longestWalkKm}) =>
      Fitness(
        run5kMinutes: run5kMinutes ?? this.run5kMinutes,
        activeDays: activeDays ?? this.activeDays,
        highestSleptM: highestSleptM ?? this.highestSleptM,
        longestWalkKm: longestWalkKm ?? this.longestWalkKm,
      );

  Json toJson() => {
    'run5kMinutes': run5kMinutes,
    'activeDays': activeDays,
    'highestSleptM': highestSleptM,
    'longestWalkKm': longestWalkKm,
  };

  factory Fitness.fromJson(Json j) => Fitness(
    run5kMinutes: j.wholeOrNull('run5kMinutes'),
    activeDays: j.whole('activeDays'),
    highestSleptM: j.whole('highestSleptM'),
    longestWalkKm: j.whole('longestWalkKm'),
  );
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    this.phone = '',
    this.city = '',
    this.role = Role.explorer,
    required this.joined,
    this.bio = '',
    this.bloodGroup,
    this.emergency,
    this.healthDeclared = false,
    this.healthNote = '',
    this.idProof,
    bool hasPromised = false,
    this.promisedOn,
    this.experience = Experience.first,
    this.fitness = const Fitness(),
    this.suspended = false,
    this.company,
    this.certifications = const [],
    this.languages = const [],
    this.xp = 0,
  }) : hasPromised = hasPromised || promisedOn != null;

  final String id;
  final String name;
  final String phone;
  final String city;
  final Role role;
  final DateTime joined;
  final String bio;
  final String? bloodGroup;
  final EmergencyContact? emergency;
  final bool healthDeclared;
  final String healthNote;

  /// Which document they will carry, "Aadhaar" or "Passport". Never the number:
  /// the app has no reason to hold one.
  final String? idProof;

  /// Whether they made the trail promise.
  final bool hasPromised;

  /// The day they did. Null for someone who promised before the app kept the
  /// day: an unknown date has to look unknown.
  final DateTime? promisedOn;
  final Experience experience;
  final Fitness fitness;
  final bool suspended;

  /// Trading name, for organisers.
  final String? company;
  final List<String> certifications;
  final List<String> languages;
  final int xp;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  /// Whether they can look after batches of their own right now.
  bool get sellsBatches => role == Role.organiser && !suspended;

  /// Whether they can be in charge of a batch right now.
  bool get leadsBatches => role == Role.leader && !suspended;

  /// One or two letters for an avatar.
  String get initials {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return '?';
    final ends = {words.first, words.last};
    return [for (final word in ends) String.fromCharCode(word.runes.first)].join().toUpperCase();
  }

  /// [bloodGroup] is given as a function, because it is the one answer here that
  /// can be taken back: `bloodGroup: () => null` is "not sure after all".
  AppUser copyWith({
    String? name,
    String? phone,
    String? city,
    Role? role,
    DateTime? joined,
    String? bio,
    String? Function()? bloodGroup,
    EmergencyContact? emergency,
    bool? healthDeclared,
    String? healthNote,
    String? idProof,
    DateTime? promisedOn,
    Experience? experience,
    Fitness? fitness,
    bool? suspended,
    String? company,
    List<String>? certifications,
    List<String>? languages,
    int? xp,
  }) => AppUser(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    city: city ?? this.city,
    role: role ?? this.role,
    joined: joined ?? this.joined,
    bio: bio ?? this.bio,
    bloodGroup: bloodGroup == null ? this.bloodGroup : bloodGroup(),
    emergency: emergency ?? this.emergency,
    healthDeclared: healthDeclared ?? this.healthDeclared,
    healthNote: healthNote ?? this.healthNote,
    idProof: idProof ?? this.idProof,
    hasPromised: hasPromised,
    promisedOn: promisedOn ?? this.promisedOn,
    experience: experience ?? this.experience,
    fitness: fitness ?? this.fitness,
    suspended: suspended ?? this.suspended,
    company: company ?? this.company,
    certifications: certifications ?? this.certifications,
    languages: languages ?? this.languages,
    xp: xp ?? this.xp,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'city': city,
    'role': role.name,
    'joined': writeInstant(joined),
    'bio': bio,
    'bloodGroup': bloodGroup,
    'emergency': emergency?.toJson(),
    'healthDeclared': healthDeclared,
    'healthNote': healthNote,
    'idProof': idProof,
    'hasPromised': hasPromised,
    'promisedOn': promisedOn == null ? null : writeDate(promisedOn!),
    'experience': experience.name,
    'fitness': fitness.toJson(),
    'suspended': suspended,
    'company': company,
    'certifications': certifications,
    'languages': languages,
    'xp': xp,
  };

  factory AppUser.fromJson(Json j) => AppUser(
    id: j.text('id'),
    name: j.text('name'),
    phone: j.text('phone'),
    city: j.text('city'),
    // An unreadable role gets the fewest permissions.
    role: enumNamed(Role.values, j['role'], Role.explorer),
    joined: j.instant('joined'),
    bio: j.text('bio'),
    bloodGroup: j.textOrNull('bloodGroup'),
    emergency: switch (j.object('emergency')) {
      final contact? => EmergencyContact.fromJson(contact),
      null => null,
    },
    healthDeclared: j.flag('healthDeclared'),
    healthNote: j.text('healthNote'),
    idProof: j.textOrNull('idProof'),
    // Before the promise was kept by itself, a chosen ID stood for it.
    hasPromised: j.flag('hasPromised', j.textOrNull('idProof') != null),
    promisedOn: DateTime.tryParse(j.text('promisedOn')),
    experience: enumNamed(Experience.values, j['experience'], Experience.first),
    fitness: Fitness.fromJson(j.object('fitness') ?? const {}),
    suspended: j.flag('suspended'),
    company: j.textOrNull('company'),
    certifications: j.texts('certifications'),
    languages: j.texts('languages'),
    xp: j.whole('xp'),
  );
}

/// The four steps that turn an Explorer into a Member.
class TrailReady {
  const TrailReady({
    required this.profile,
    required this.emergency,
    required this.health,
    required this.id,
  });

  factory TrailReady.of(AppUser user) => TrailReady(
    profile: _filled(user.name) && _filled(user.phone) && _filled(user.city),
    emergency: _filled(user.emergency?.name) && _filled(user.emergency?.phone),
    health: user.healthDeclared,
    id: _filled(user.idProof) && user.hasPromised,
  );

  /// Name, phone and city.
  final bool profile;

  /// Someone to call, with a number.
  final bool emergency;

  /// The health declaration is signed.
  final bool health;

  /// Says which photo ID they will carry, and has made the trail promise.
  final bool id;

  int get done => [profile, emergency, health, id].where((step) => step).length;

  bool get complete => done == 4;

  static bool _filled(String? text) => text != null && text.trim().isNotEmpty;
}
