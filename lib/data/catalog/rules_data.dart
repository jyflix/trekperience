import '../../domain/models/trek.dart';

/// Something a state asks of the people who walk there.
class StateRule {
  const StateRule({
    required this.title,
    required this.text,
    this.states = const {},
    this.trekId,
    this.url,
  });

  final String title;
  final String text;
  final Set<String> states;

  /// Set when the rule belongs to one trail rather than a whole state.
  final String? trekId;

  /// Where to apply or pay, when there is an official page.
  final String? url;

  bool appliesTo(Trek trek) => trekId == null ? states.contains(trek.state) : trekId == trek.id;
}

/// When these were last checked. Rules change; always tell people to confirm.
const rulesCheckedOn = '2027-01-01';

/// True everywhere in India.
const plasticRule =
    'Listed single-use plastic items, such as plastic cutlery, cups, straws and '
    'thin wrapping film, have been banned across India since 1 July 2022.';

/// The pages behind these are listed in tool/catalog/safety.json.
const stateRules = [
  StateRule(
    title: 'Waste deposit at Galu',
    trekId: 'triund',
    text:
        'Trekkers leave a refundable ₹500 deposit at the Galu check-post and get '
        'a waste bag. Bring your waste down in it to get the money back.',
  ),
  StateRule(
    title: 'Litter and bottles',
    states: {'Himachal Pradesh'},
    text: 'Littering costs up to ₹1,500, and taxis and buses must carry a bin.',
  ),
  StateRule(
    title: 'Photo ID for check-posts',
    states: {'Himachal Pradesh'},
    text:
        'Indians need no permit for Kinnaur and Spiti, but check-posts ask for a '
        'photo ID.',
  ),
  StateRule(
    title: 'No single-use plastic',
    states: {'Ladakh'},
    text:
        'The fine is ₹10,000 for plastic and ₹5,000 for littering. Leave plastic '
        'bottles at home: bags are checked at Leh airport and entry points.',
  ),
  StateRule(
    title: 'Fee slip',
    states: {'Ladakh'},
    text:
        'Indian citizens need no inner line permit for the usual valleys. Pay the '
        'environment and wildlife fees online, then carry the slip and a photo ID. '
        'Check-posts ask for it.',
    url: 'https://lahdclehpermit.in',
  ),
  StateRule(
    title: 'Small plastic bottles are banned',
    states: {'Sikkim'},
    text:
        'Packaged water in plastic bottles of 2 litres or less is banned across '
        'the state. Carry your own bottle.',
  ),
  StateRule(
    title: 'Waste comes down with you',
    states: {'Uttarakhand'},
    text:
        'The forest department tells trekkers to carry their waste down. On Char '
        'Dham routes many bottles and packets carry a ₹10 deposit, refunded when '
        'you return the empty.',
  ),
  StateRule(
    title: 'Camping in bugyals',
    states: {'Uttarakhand'},
    text:
        'The 2018 ban on camping in high meadows is reported to have been set '
        'aside in July 2026. Forest permits are still needed. Ask the range '
        'office before you plan a meadow camp.',
  ),
  StateRule(
    title: 'Inner line permit',
    states: {'Nagaland'},
    text:
        'Every Indian citizen from outside the state needs one. Apply online and '
        'carry a printed copy.',
    url: 'https://ilp.nagaland.gov.in',
  ),
  StateRule(
    title: 'Inner line permit',
    states: {'Arunachal Pradesh'},
    text:
        'Every Indian citizen from outside the state needs one. Apply online and '
        'carry a printed copy.',
    url: 'https://eilp.arunachal.gov.in',
  ),
  StateRule(
    title: 'Inner line permit',
    states: {'Mizoram'},
    text:
        'Every Indian citizen from outside the state needs one. Apply online and '
        'carry a printed copy.',
    url: 'https://ilp.mizoram.gov.in',
  ),
  StateRule(
    title: 'Inner line permit',
    states: {'Manipur'},
    text:
        'Every Indian citizen from outside the state needs one. Apply online and '
        'carry a printed copy.',
    url: 'https://manipurilponline.mn.gov.in',
  ),
  StateRule(
    title: 'Visitor registration',
    states: {'Meghalaya'},
    text:
        'No inner line permit. Registration for visitors was announced in July '
        '2026 and was not yet in force in November 2026. Check before you travel.',
  ),
  StateRule(
    title: 'Plastic in the hills',
    states: {'Kerala'},
    text:
        'In listed hill spots, water bottles under 5 litres, soft drink bottles '
        'under 2 litres and single-use plastic are banned.',
  ),
  StateRule(
    title: 'Plastic in the hills',
    states: {'Tamil Nadu'},
    text:
        '28 plastic items are banned in the Nilgiris, Kodaikanal and the Western '
        'Ghats. Vehicles carrying them can be seized.',
  ),
];

/// What applies on [trek], the trail's own rules first.
List<StateRule> rulesFor(Trek trek) => [
  for (final r in stateRules)
    if (r.trekId != null && r.appliesTo(trek)) r,
  for (final r in stateRules)
    if (r.trekId == null && r.appliesTo(trek)) r,
];
