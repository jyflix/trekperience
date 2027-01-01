/// What the app tells people about staying alive on a trail.
///
/// Worded from the sources in tool/catalog/safety.json: the Wilderness Medical
/// Society and CDC altitude guidance, the 2018 Lake Louise paper, IMD, NDMA and
/// DGRE. It leaves medicine doses out on purpose. Those belong to a doctor or
/// a trained leader, not to a phone.
library;

/// A condition where one sign is enough to act on.
typedef RedFlag = ({String name, String what, List<String> signs, String act});

/// One thing to know, with a heading.
typedef SafetyNote = ({String title, String text});

abstract final class Safety {
  // Altitude

  static const symptomCheckIsNot =
      'This is a symptom check, not a diagnosis. Act on how the person looks '
      'and feels, even when the score is low.';

  /// Too early, and a long drive looks like altitude sickness.
  static const waitBeforeScoring =
      'Wait until you have been at this height for 6 hours. Before that, '
      'tiredness from travel can look like altitude sickness.';

  /// Goes under a list of the signs.
  static const redFlagRule = 'Any one of these is an emergency. $redFlagAct';

  /// What to do about one, where the signs are not listed.
  static const redFlagAct =
      'Start down at once if the path is safe, never leave the person alone, '
      'and call 112. Do not wait to see if it passes.';

  static const brain = (
    name: 'HACE',
    what: 'Swelling of the brain',
    signs: [
      'Walks as if drunk, or cannot walk heel to toe in a straight line',
      'Confused, or makes no sense',
      'Behaves oddly for that person',
      'Very drowsy, or hard to wake',
    ],
    act:
        'Go down at once, usually 300 to 1,000 m, until the symptoms go. Never '
        'send the person down alone. Give oxygen if you have it.',
  );

  static const lungs = (
    name: 'HAPE',
    what: 'Fluid in the lungs',
    signs: [
      'Breathless even at rest',
      'Cough together with breathlessness',
      'Very weak, or suddenly much slower than the group',
      'Tight or full chest',
      'Blue or grey lips',
      'Fast breathing and a fast pulse at rest',
    ],
    act:
        'Go down at least 1,000 m, or until the symptoms go. Give oxygen if '
        'you have it. Take their rucksack, or carry them: effort makes it '
        'worse. Keep them warm.',
  );

  static const walkTest =
      'Ask the person to walk heel to toe in a straight line for about 10 '
      'steps. If they sway, step off the line or fall, and there is no other '
      'reason for it, treat it as HACE.';

  static const medicine =
      'Medicine for altitude sickness is for a doctor or a trained leader to '
      'give. It never replaces going down.';

  static const acclimatise = <SafetyNote>[
    (
      title: '500 m a night',
      text:
          'Above 3,000 m, do not raise the height you sleep at by more than '
          '500 m a night.',
    ),
    (
      title: 'Rest every 3 to 4 days',
      text:
          'On a rest day you sleep at the same height. A short walk higher up '
          'is fine.',
    ),
    (
      title: 'When camps are far apart',
      text:
          'If the next camp is a bigger jump, add a rest night before or after '
          'it.',
    ),
    (
      title: 'Climb high, sleep low',
      text:
          'The height you sleep at matters more than the height you touch by '
          'day.',
    ),
    (
      title: 'Never higher with symptoms',
      text: 'However small they are. If they get worse while you rest, go down.',
    ),
  ];

  static const ladakhArrival =
      'Ladakh’s official advice is to rest for at least 48 hours in Leh, at '
      '3,500 m, before going higher. Coming by road does not remove the need.';

  // Oxygen readings

  static const oximeterSteps = [
    'Sit still for 5 minutes',
    'Warm your hands and wipe off nail polish',
    'Breathe as you normally do',
    'Wait until the number holds steady',
    'Take three readings and note the average',
    'Measure at the same time each day',
  ];

  static const oximeterLimits =
      'No single number separates well from ill. A reading far below the rest '
      'of the group at the same camp is a warning. Below 80 the device itself '
      'becomes less reliable.';

  // Calling for help

  static const distressCall =
      'Six signals in one minute, one every 10 seconds. Wait one minute. '
      'Repeat until someone answers.';
  static const distressReply = 'The answer is three signals in one minute, one every 20 seconds.';
  static const helicopterYes = 'Both arms up, like the letter Y: yes, we need help.';
  static const helicopterNo = 'One arm up and one arm down, like the letter N: no, we do not.';
  static const helicopterDoNotWave =
      'Do not wave at a helicopter. A one-arm wave can be read as no.';

  static const satellite =
      'Satellite phones and messengers such as Garmin inReach are illegal in '
      'India without a licence. Trekkers have been detained for carrying one.';

  // Hazards

  static const lightning = (
    title: 'Lightning',
    text:
        'At the first thunder, get off ridges, summits and open meadows, and '
        'away from water and lone trees. Spread out but stay in sight. '
        'Crouching is a last resort, not a plan. Wait 30 minutes after the last '
        'thunder before you go back up.',
  );

  static const river = (
    title: 'Crossing a stream',
    text:
        'Snow-fed streams run lowest in the early morning, so cross then. Undo '
        'your hip belt and chest strap, face upstream, use a pole and move one '
        'foot at a time. If moving water is above your knees, or you cannot '
        'see the bottom, do not cross. Wait or go back.',
  );

  static const flood = (
    title: 'Flash flood',
    text:
        'Never camp in a nala or beside a stream in the rains. If the water '
        'rises, turns muddy or you hear a roar upstream, climb to high ground '
        'at once and leave your things. Never wade into flood water: 15 cm of '
        'it, moving fast, can knock an adult over.',
  );

  static const avalanche = (
    title: 'Avalanche',
    text:
        'Most run on slopes of 30 to 45 degrees, often within 24 hours of heavy '
        'snow. Stay off and out from under such slopes, and cross doubtful '
        'ground one at a time. Turn back if you see fresh slides or cracks.',
  );

  static const leeches = (
    title: 'Leeches',
    text:
        'Tuck trousers into leech socks and check every hour. Slide a '
        'fingernail under the thin end to break its seal, then flick it off. Do '
        'not burn or salt it. Wash with soap and press with a clean cloth. '
        'Oozing for a few hours is common.',
  );

  static const hazards = [lightning, river, flood, avalanche, leeches];

  /// What the India Meteorological Department's colours ask of you.
  static const imdColours = <SafetyNote>[
    (title: 'Green', text: 'No warning'),
    (title: 'Yellow', text: 'Watch. Keep checking'),
    (title: 'Orange', text: 'Be prepared. Do not trek'),
    (title: 'Red', text: 'Take action. Do not trek'),
  ];

  // Leaving no trace

  static const leaveNoTrace = <SafetyNote>[
    (
      title: 'Carry it back',
      text:
          'Every wrapper, wet wipe, bottle and battery you brought goes home '
          'with you.',
    ),
    (
      title: 'Toilet',
      text:
          'Dig 15 to 20 cm deep, at least 60 m (70 to 80 paces) from water, '
          'camp and the path. Cover it. Paper and pads go back in a zip bag.',
    ),
    (
      title: 'Washing',
      text:
          'Carry water 60 m from the stream. Use very little soap, even if it '
          'is biodegradable.',
    ),
    (
      title: 'Camp',
      text:
          'At least 60 m from streams and lakes, on ground that is already '
          'used.',
    ),
  ];

  // Getting fit

  static const trainingOverview =
      'Eight weeks, four sessions in most weeks: one run, one stair climb, one '
      'strength session and one long walk. Keep at least one full rest day a '
      'week.';
  static const trainingTarget =
      'Jog 5 km in under 35 minutes before the trek. Indian trek companies '
      'commonly ask for this.';
  static const trainingTargetMinutes = 35;
  static const trainingSteppingStone = '5 km in under 40 minutes is a fair goal on the way there.';
  static const trainingCaution =
      'See a doctor first if you have heart, lung, blood pressure or joint '
      'trouble, or have not exercised for a long time. Stop and get help for '
      'chest pain, fainting or breathlessness that does not settle.';

  // Calling for help, in one line

  static const call112 =
      'Dial 112 first. It works across India and reaches police, fire, '
      'ambulance and disaster response.';

  // Leaders

  static const certifications = <({String short, String name, String about})>[
    (
      short: 'BMC',
      name: 'Basic Mountaineering Course',
      about: 'About 28 days at a national institute such as NIM or HMI.',
    ),
    (
      short: 'AMC',
      name: 'Advanced Mountaineering Course',
      about: 'About 28 days. Needs grade A in BMC.',
    ),
    (
      short: 'MOI',
      name: 'Method of Instruction',
      about: 'For people who want to teach climbing. Needs grade A in AMC.',
    ),
    (short: 'SAR', name: 'Search and Rescue', about: 'Rescue training after the advanced course.'),
    (
      short: 'WFR',
      name: 'Wilderness First Responder',
      about:
          '70 to 80 hours. The usual standard for people who lead multi-day '
          'treks.',
    ),
    (short: 'WAFA', name: 'Wilderness Advanced First Aid', about: '40 hours. A step below WFR.'),
    (short: 'CPR', name: 'Cardiopulmonary resuscitation', about: 'Often taught together with WFR.'),
  ];
}
