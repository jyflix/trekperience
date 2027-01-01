import '../../domain/domain.dart';
import 'dice.dart';
import 'moments.dart';

/// The accounts anyone can step into from the sign-in screen, one per role.
abstract final class DemoAccounts {
  static const explorer = 'u-ishaan';
  static const member = 'u-ananya';
  static const leader = 'u-stanzin';
  static const organiser = 'u-meera';
  static const admin = 'u-kabir';

  static const all = [explorer, member, leader, organiser, admin];

  /// For a seat on a trek. Everybody else gets one by chance.
  static const ages = {explorer: 24, member: 29, leader: 34, organiser: 41, admin: 45};
}

/// The rest of the cast that other seeds refer to by name.
abstract final class Cast {
  // Organisers
  static const zoya = 'u-zoya';
  static const rohan = 'u-rohan';

  // Leaders
  static const bikram = 'u-bikram';
  static const pema = 'u-pema';
  static const farooq = 'u-farooq';
  static const sayali = 'u-sayali';
  static const arjun = 'u-arjun';

  // Members
  static const aditya = 'u-aditya';
  static const anita = 'u-anita';
  static const arnab = 'u-arnab';
  static const debjani = 'u-debjani';
  static const divya = 'u-divya';
  static const fatima = 'u-fatima';
  static const harpreet = 'u-harpreet';
  static const imran = 'u-imran';
  static const joel = 'u-joel';
  static const kavya = 'u-kavya';
  static const lalrin = 'u-lalrin';
  static const meenakshi = 'u-meenakshi';
  static const nikhil = 'u-nikhil';
  static const omkar = 'u-omkar';
  static const prabin = 'u-prabin';
  static const prachi = 'u-prachi';
  static const rahul = 'u-rahul';
  static const ritika = 'u-ritika';
  static const siddharth = 'u-siddharth';
  static const sneha = 'u-sneha';
  static const tsering = 'u-tsering';
  static const vikram = 'u-vikram';
  static const yash = 'u-yash';
  static const zara = 'u-zara';

  // New, or in trouble
  static const manav = 'u-manav';
  static const rhea = 'u-rhea';
  static const lucky = 'u-lucky';
  static const pankaj = 'u-pankaj';
}

/// Everyone in the demo world. All of them are made up.
List<AppUser> seedPeople(Moments when) => [
  AppUser(
    id: DemoAccounts.explorer,
    name: 'Ishaan Rao',
    city: 'Bengaluru',
    joined: when.ago(minutes: 40),
  ),
  AppUser(
    id: DemoAccounts.member,
    name: 'Ananya Deshmukh',
    phone: _phone(2),
    city: 'Pune',
    role: Role.member,
    joined: when.ago(days: 1300),
    bio: 'Forts on weekends, mountains once a year. Slow uphill, last to bed.',
    bloodGroup: 'B+',
    emergency: EmergencyContact(name: 'Sunita Deshmukh', phone: _phone(102), relation: 'Mother'),
    healthDeclared: true,
    healthNote: 'Mild asthma. Carries an inhaler.',
    idProof: 'Aadhaar',
    promisedOn: when.ago(days: 1300),
    experience: Experience.few,
    fitness: const Fitness(run5kMinutes: 33, activeDays: 4, highestSleptM: 3430, longestWalkKm: 18),
    languages: const ['Marathi', 'Hindi', 'English'],
  ),
  AppUser(
    id: DemoAccounts.leader,
    name: 'Stanzin Dolma',
    phone: _phone(3),
    city: 'Leh',
    role: Role.leader,
    joined: when.ago(days: 1240),
    bio:
        'Grew up at 3,500 metres. Eleven seasons of leading, nobody left '
        'behind.',
    bloodGroup: 'O+',
    emergency: EmergencyContact(name: 'Tashi Namgyal', phone: _phone(103), relation: 'Brother'),
    healthDeclared: true,
    idProof: 'Aadhaar',
    promisedOn: when.ago(days: 1240),
    experience: Experience.seasoned,
    fitness: const Fitness(run5kMinutes: 24, activeDays: 6, highestSleptM: 5400, longestWalkKm: 32),
    certifications: const [
      'Basic Mountaineering Course (BMC)',
      'Advanced Mountaineering Course (AMC)',
      'Wilderness First Responder (WFR)',
    ],
    languages: const ['Ladakhi', 'Hindi', 'English'],
    xp: 3120,
  ),
  AppUser(
    id: DemoAccounts.organiser,
    name: 'Meera Negi',
    phone: _phone(4),
    city: 'Dehradun',
    role: Role.organiser,
    joined: when.ago(days: 1500),
    bio:
        'Small groups, short briefings, long lunches. Mostly Garhwal and '
        'Himachal.',
    bloodGroup: 'A+',
    emergency: EmergencyContact(name: 'Devendra Negi', phone: _phone(104), relation: 'Husband'),
    healthDeclared: true,
    idProof: 'Aadhaar',
    promisedOn: when.ago(days: 1500),
    experience: Experience.seasoned,
    company: 'Kedar Ridge Treks',
    languages: const ['Garhwali', 'Hindi', 'English'],
    xp: 860,
  ),
  AppUser(
    id: DemoAccounts.admin,
    name: 'Kabir Menon',
    phone: _phone(5),
    city: 'Kochi',
    role: Role.admin,
    joined: when.ago(days: 1620),
    bio: 'Keeps the lights on and the safety desk awake.',
    emergency: EmergencyContact(name: 'Leela Menon', phone: _phone(105), relation: 'Mother'),
    healthDeclared: true,
    idProof: 'Passport',
    promisedOn: when.ago(days: 1620),
    experience: Experience.few,
    languages: const ['Malayalam', 'Hindi', 'English'],
    xp: 540,
  ),
  for (final (index, line) in _others.indexed) _person(when, index, line),
];

/// Numbers that look right but can never ring: no Indian number starts with a
/// zero, and the app has call buttons.
String _phone(int n) => '+91 00000 ${'$n'.padLeft(5, '0')}';

/// Whether [phone] belongs to somebody made up. Say so, rather than let anyone
/// count on a number that cannot ring.
bool isSampleNumber(String phone) => phone.replaceAll(' ', '').startsWith('+9100000');

typedef _Line = ({String id, String name, String city, String speaks, Role role});

AppUser _person(Moments when, int index, _Line line) {
  final dice = Dice(line.id);
  final isNew = line.role == Role.explorer;
  final isLeader = line.role == Role.leader;
  final experience = switch (line.role) {
    Role.explorer => Experience.first,
    Role.member => dice.pick(const [
      Experience.first,
      Experience.few,
      Experience.few,
      Experience.seasoned,
    ]),
    _ => Experience.seasoned,
  };
  final joined = when.ago(days: isNew ? dice.between(2, 20) : dice.between(220, 1100));
  return AppUser(
    id: line.id,
    name: line.name,
    phone: _phone(20 + index),
    city: line.city,
    role: line.role,
    joined: joined,
    bloodGroup: dice.pick(const ['A+', 'B+', 'B+', 'O+', 'O+', 'AB+', 'O-']),
    emergency: isNew
        ? null
        : _contact(dice.pick(_relatives), line.name.split(' ').last, _phone(120 + index)),
    healthDeclared: !isNew,
    idProof: isNew ? null : dice.pick(const ['Aadhaar', 'Passport', 'Voter ID']),
    promisedOn: isNew ? null : joined,
    experience: experience,
    fitness: Fitness(
      run5kMinutes: dice.between(isLeader ? 23 : 27, isLeader ? 29 : 42),
      activeDays: dice.between(isLeader ? 5 : 1, isLeader ? 7 : 6),
      highestSleptM: switch (experience) {
        Experience.first => 0,
        Experience.few => dice.between(18, 36) * 100,
        Experience.seasoned => dice.between(38, 52) * 100,
      },
      longestWalkKm: dice.between(6, 24),
    ),
    suspended: line.id == Cast.pankaj,
    company: switch (line.id) {
      Cast.zoya => 'Chinar Trail House',
      Cast.rohan => 'Karvi Hill Walks',
      _ => null,
    },
    certifications: isLeader
        ? [
            'Basic Mountaineering Course (BMC)',
            dice.pick(const [
              'Wilderness First Aid (WFA)',
              'Wilderness First Responder (WFR)',
              'Advanced Mountaineering Course (AMC)',
            ]),
          ]
        : const [],
    languages: [line.speaks, 'Hindi', 'English'],
    xp: switch (line.role) {
      Role.explorer => 0,
      Role.leader => dice.between(1500, 2900),
      _ => dice.between(60, 1900),
    },
  );
}

const _relatives = [
  ('Asha', 'Mother'),
  ('Ramesh', 'Father'),
  ('Kiran', 'Spouse'),
  ('Shanti', 'Aunt'),
  ('Suresh', 'Brother'),
  ('Noor', 'Sister'),
];

EmergencyContact _contact((String, String) relative, String surname, String phone) =>
    EmergencyContact(name: '${relative.$1} $surname', phone: phone, relation: relative.$2);

const List<_Line> _others = [
  (id: Cast.zoya, name: 'Zoya Wani', city: 'Srinagar', speaks: 'Kashmiri', role: Role.organiser),
  (id: Cast.rohan, name: 'Rohan Kulkarni', city: 'Pune', speaks: 'Marathi', role: Role.organiser),
  (
    id: Cast.bikram,
    name: 'Bikram Panwar',
    city: 'Uttarkashi',
    speaks: 'Garhwali',
    role: Role.leader,
  ),
  (id: Cast.pema, name: 'Pema Bhutia', city: 'Yuksom', speaks: 'Nepali', role: Role.leader),
  (id: Cast.farooq, name: 'Farooq Lone', city: 'Sonamarg', speaks: 'Kashmiri', role: Role.leader),
  (id: Cast.sayali, name: 'Sayali Bhosale', city: 'Satara', speaks: 'Marathi', role: Role.leader),
  (
    id: Cast.arjun,
    name: 'Arjun Hegde',
    city: 'Chikkamagaluru',
    speaks: 'Kannada',
    role: Role.leader,
  ),
  (id: Cast.aditya, name: 'Aditya Mohanty', city: 'Bhubaneswar', speaks: 'Odia', role: Role.member),
  (id: Cast.anita, name: 'Anita Kujur', city: 'Ranchi', speaks: 'Kurukh', role: Role.member),
  (id: Cast.arnab, name: 'Arnab Bora', city: 'Guwahati', speaks: 'Assamese', role: Role.member),
  (
    id: Cast.debjani,
    name: 'Debjani Mukherjee',
    city: 'Kolkata',
    speaks: 'Bengali',
    role: Role.member,
  ),
  (
    id: Cast.divya,
    name: 'Divya Krishnan',
    city: 'Thiruvananthapuram',
    speaks: 'Malayalam',
    role: Role.member,
  ),
  (id: Cast.fatima, name: 'Fatima Sheikh', city: 'Hyderabad', speaks: 'Urdu', role: Role.member),
  (
    id: Cast.harpreet,
    name: 'Harpreet Gill',
    city: 'Ludhiana',
    speaks: 'Punjabi',
    role: Role.member,
  ),
  (id: Cast.imran, name: 'Imran Qureshi', city: 'Bhopal', speaks: 'Urdu', role: Role.member),
  (id: Cast.joel, name: "Joel D'Souza", city: 'Panaji', speaks: 'Konkani', role: Role.member),
  (id: Cast.kavya, name: 'Kavya Reddy', city: 'Visakhapatnam', speaks: 'Telugu', role: Role.member),
  (id: Cast.lalrin, name: 'Lalrinpuii Sailo', city: 'Aizawl', speaks: 'Mizo', role: Role.member),
  (
    id: Cast.meenakshi,
    name: 'Meenakshi Sundaram',
    city: 'Madurai',
    speaks: 'Tamil',
    role: Role.member,
  ),
  (id: Cast.nikhil, name: 'Nikhil Rawat', city: 'Pauri', speaks: 'Garhwali', role: Role.member),
  (id: Cast.omkar, name: 'Omkar Jadhav', city: 'Kolhapur', speaks: 'Marathi', role: Role.member),
  (id: Cast.prabin, name: 'Prabin Gurung', city: 'Siliguri', speaks: 'Nepali', role: Role.member),
  (id: Cast.prachi, name: 'Prachi Shah', city: 'Ahmedabad', speaks: 'Gujarati', role: Role.member),
  (
    id: Cast.rahul,
    name: 'Rahul Nambiar',
    city: 'Kozhikode',
    speaks: 'Malayalam',
    role: Role.member,
  ),
  (id: Cast.ritika, name: 'Ritika Chauhan', city: 'Shimla', speaks: 'Pahari', role: Role.member),
  (id: Cast.siddharth, name: 'Siddharth Jha', city: 'Patna', speaks: 'Maithili', role: Role.member),
  (id: Cast.sneha, name: 'Sneha Patil', city: 'Nashik', speaks: 'Marathi', role: Role.member),
  (id: Cast.tsering, name: 'Tsering Angmo', city: 'Kargil', speaks: 'Ladakhi', role: Role.member),
  (id: Cast.vikram, name: 'Vikram Iyer', city: 'Chennai', speaks: 'Tamil', role: Role.member),
  (id: Cast.yash, name: 'Yash Agarwal', city: 'Jaipur', speaks: 'Marwari', role: Role.member),
  (id: Cast.zara, name: 'Zara Ansari', city: 'Lucknow', speaks: 'Urdu', role: Role.member),
  (id: Cast.pankaj, name: 'Pankaj Mehra', city: 'Ghaziabad', speaks: 'Punjabi', role: Role.member),
  (id: Cast.lucky, name: 'Lucky Sethi', city: 'Gurugram', speaks: 'Punjabi', role: Role.member),
  (id: Cast.manav, name: 'Manav Bhatia', city: 'Delhi', speaks: 'Punjabi', role: Role.member),
  (id: Cast.rhea, name: 'Rhea Pinto', city: 'Mumbai', speaks: 'Konkani', role: Role.explorer),
];
