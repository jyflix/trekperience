import 'package:material_ui/material_ui.dart';

import '../../domain/domain.dart';

/// The four switches, in the words of the people they touch.
enum PlatformFlag {
  booking(
    name: 'Booking',
    inRecord: 'booking',
    does: 'Members and leaders can book seats on any open batch.',
    effect: 'Nobody can book a seat. Trips already booked stay as they are, and can still be cancelled.',
    unusual: 'Booking is closed',
    unusualIcon: Icons.event_busy_outlined,
  ),
  campfire(
    name: 'Campfire',
    inRecord: 'the campfire',
    does: 'Members, leaders and organisers can post, reply and plan rides together.',
    effect:
        'Everyone can still read, say shabash and report. Nobody can post, reply or join a ride.',
    unusual: 'The campfire is closed',
    unusualIcon: Icons.speaker_notes_off_outlined,
  ),
  signUps(
    name: 'New accounts',
    inRecord: 'new sign-ups',
    does: 'Anyone with an Indian mobile number can open an account.',
    effect:
        'People without an account are turned away at the door. Everyone else signs in as before.',
    unusual: 'New accounts are closed',
    unusualIcon: Icons.person_add_disabled_outlined,
  ),
  drill(
    name: 'SOS drill',
    inRecord: 'SOS drills',
    does: 'Every SOS counts as real.',
    effect:
        'Every call for help is marked as a drill, a real one too. Answer each of them, '
        'and end the drill as soon as it is over.',
    unusual: 'An SOS drill is running',
    unusualIcon: Icons.campaign_outlined,
  );

  const PlatformFlag({
    required this.name,
    required this.inRecord,
    required this.does,
    required this.effect,
    required this.unusual,
    required this.unusualIcon,
  });

  final String name;

  /// What the store calls it when it writes down who flipped it.
  final String inRecord;

  /// What holds on an ordinary day.
  final String does;

  /// What holds once it is flipped, and for whom.
  final String effect;

  /// The flipped state as a headline.
  final String unusual;
  final IconData unusualIcon;

  /// "Close the campfire?"
  String get noun => switch (this) {
    booking => 'booking',
    campfire => 'the campfire',
    signUps => 'new accounts',
    drill => 'the drill',
  };

  /// Whether things are as they are on an ordinary day.
  bool isUsual(AppFlags flags) => switch (this) {
    booking => flags.bookingOpen,
    campfire => flags.campfireOpen,
    signUps => flags.newSignups,
    drill => !flags.sosDrill,
  };

  /// [flags] with this one flipped.
  AppFlags flip(AppFlags flags) => switch (this) {
    booking => flags.copyWith(bookingOpen: !flags.bookingOpen),
    campfire => flags.copyWith(campfireOpen: !flags.campfireOpen),
    signUps => flags.copyWith(newSignups: !flags.newSignups),
    drill => flags.copyWith(sosDrill: !flags.sosDrill),
  };

  /// Who last flipped it away from the ordinary, or null when that was too
  /// long ago to be in the record. Meant for a flag that is not as usual.
  AuditEntry? flippedBy(List<AuditEntry> record) {
    final wanted = 'Turned $inRecord ${this == drill ? 'on' : 'off'}';
    for (final entry in record) {
      if (entry.text == wanted) return entry;
    }
    return null;
  }
}
