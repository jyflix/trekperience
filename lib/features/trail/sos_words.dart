import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/fix_words.dart';
import '../../core/util/format.dart';
import '../../data/live/live_trek.dart';
import '../../data/live/position_source.dart';
import '../../data/store/bookings.dart';
import '../../data/store/incidents.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'trail_plan.dart';

/// The leader of the batch this person is out with today. The app tells them
/// about an SOS, and the admin. Null when there is none or it is themselves.
final myLeaderProvider = Provider<AppUser?>((ref) {
  final me = ref.watch(currentUserProvider)?.id;
  for (final trip in ref.watch(myTripsProvider)) {
    final leader = trip.batch.leaderId;
    final out =
        trip.batch.status == BatchStatus.onTrail && trip.bookerGoes && !trip.booking.isCancelled;
    if (out && leader != null && leader != me) return ref.watch(userByIdProvider(leader));
  }
  return null;
});

/// What is known about where somebody is when they call for help. What is not
/// known stays null: a rescue sent to a guess is worse than one that has to ask.
@immutable
class Whereabouts {
  const Whereabouts({this.trek, this.stretch, this.heightM, this.fix, this.lastFix});

  /// [trek] is the one the call is filed under, if any. [fix] is the best
  /// position there is, however old. A simulated walk says nothing about where
  /// the phone is, so it adds nothing here, and a paused one says only where it
  /// was paused.
  factory Whereabouts.of({required LiveTrek live, required DateTime now, Trek? trek, Fix? fix}) {
    final walked = _isRecording(live, now) && trek != null && live.trekId == trek.id;
    final isCurrent = fix?.isCurrentAt(now) ?? false;
    return Whereabouts(
      trek: trek,
      stretch: walked ? _stretch(live, trek) : null,
      heightM: isCurrent ? heightOf(fix!, live) : null,
      fix: isCurrent ? fix : null,
      lastFix: isCurrent ? null : fix,
    );
  }

  final Trek? trek;

  /// The position that went out with [call]. Null when it does not say when the
  /// phone was there: then nobody can tell how old it is.
  static Fix? keptIn(Incident call) => call.hasPosition && call.positionAt != null
      ? Fix(
          lat: call.lat!,
          lng: call.lng!,
          accuracyM: (call.positionWithinM ?? 0).toDouble(),
          at: call.positionAt!,
          altitudeM: call.altitudeM?.toDouble(),
        )
      : null;

  /// Whether [live] says on which trek somebody is. A walk that was paused and
  /// forgotten stays on for weeks, and would send a rescue to the wrong valley.
  static bool isOut(LiveTrek live, Trek trek, DateTime now) {
    if (!live.isOn || live.simulated) return false;
    final began = live.startedAt;
    return live.isMoving || (began != null && now.difference(began) < Duration(days: trek.days));
  }

  /// The part of the route they are on, going by the distance walked.
  final String? stretch;
  final int? heightM;

  /// Where they are. Say how old it is all the same.
  final Fix? fix;

  /// Where the phone was when it last knew, too long ago to go there and look.
  /// Only without a [fix].
  final Fix? lastFix;

  /// A real walk that has heard from the sky lately, so that its distance says
  /// where somebody is.
  static bool _isRecording(LiveTrek live, DateTime now) =>
      live.isOn && !live.simulated && (live.fix?.isCurrentAt(now) ?? false);

  /// The height that belongs to [fix]. A walk smooths the heights of its own
  /// positions, and they are of no use to any other.
  static int? heightOf(Fix fix, LiveTrek live) =>
      identical(fix, live.fix) && !live.simulated && fix.altitudeM != null
      ? live.altitudeM
      : fix.altitudeM?.round();

  static String? _stretch(LiveTrek live, Trek trek) {
    final next = live.nextOn(trek);
    final along = live.alongOf(trek);
    final last = trek.waypoints.where((place) => place.km <= along + .05).lastOrNull;
    return switch ((last, next)) {
      (final last?, final next?) => 'From ${placeName(last)} towards ${placeName(next)}',
      (final last?, null) => 'Near ${placeName(last)}',
      (null, final next?) => 'Before ${placeName(next)}',
      (null, null) => null,
    };
  }

  /// "Brahmatal, Chamoli district, Uttarakhand".
  String? get region =>
      trek == null ? null : '${trek!.name}, ${trek!.district} district, ${trek!.state}';
}

/// How far a position can be trusted, and how old it is: "Within 12 m, 4 min
/// ago, at 6:40 pm".
String trustIn(Fix fix, DateTime now) => '${Format.capital(fix.within)}, ${fix.foundWhen(now)}';

/// For the people who get the call, when nobody knows where the phone is now.
/// It is kept and read later, perhaps next to a position found since, so it goes
/// by the day and the hour and not by how long ago that was.
String lastPlaceNote(Fix fix) =>
    'The position was not known at the time of the call. The phone was last at '
    '${fix.coordinates}, at ${Format.time(fix.at)} on ${Format.day(fix.at)}, ${fix.within}.';

/// Stands before whatever leaves the app in a drill.
const drillWarning = 'DRILL. This is a practice, not an emergency.';

/// The text message to the emergency contact. It opens ready to send; the
/// person holding the phone presses send.
String sosMessage({
  required Whereabouts at,
  required DateTime now,
  required bool isDrill,
  required bool feet,
  String? name,
  String? reason,
}) => [
  if (isDrill) drillWarning,
  'SOS. I need help.${reason == null ? '' : ' $reason.'}',
  ?name,
  if (at.region case final region?) 'On the trek $region',
  if (at.stretch case final stretch?) '$stretch, going by the distance walked',
  if (at.heightM case final height?) 'Height about ${Format.altitude(height, feet: feet)}',
  if (at.fix case final fix?) ...[
    'Position ${fix.coordinates}. ${trustIn(fix, now)}.',
    _map(fix),
  ] else if (at.lastFix case final last?) ...[
    'My phone does not know where I am now. It was last at ${last.coordinates}, '
        '${last.foundWhen(now)}, ${last.within}.',
    _map(last),
  ] else
    'My phone has no position.',
  'Written ${Format.day(now)}, ${Format.time(now)}',
].join('\n');

String _map(Fix fix) =>
    'https://www.google.com/maps/search/?api=1&query=${fix.lat.toStringAsFixed(5)},'
    '${fix.lng.toStringAsFixed(5)}';

/// What the header says about a call. While it is open that is the next thing to
/// do, and never that somebody has been reached: the app reaches nobody.
String sosHeadline(Incident call) => switch (call.status) {
  IncidentStatus.resolved => isSafeByOwnWord(call) ? 'You are safe' : 'Your SOS is closed',
  // The band above it says that it is a drill, and "I am safe" needs the room.
  _ when call.isDrill => 'You would call 112',
  IncidentStatus.raised => 'Now call 112',
  IncidentStatus.acknowledged || IncidentStatus.responding => 'Have you called 112?',
};

/// Under it: what the app has done, which is to write it down.
String sosDetail(Incident call) => 'Noted in the app at ${Format.time(call.createdAt)}';

/// What the app's part in it is worth, without any gilding: first what matters,
/// then the rest. [leader] is the one of today's batch.
(String, String) sosTruth(Incident call, AppUser? leader) {
  if (call.status == IncidentStatus.raised) {
    final who = leader == null ? 'the admin' : '${leader.firstName} and the admin';
    return (
      'The app has told nobody outside this phone.',
      call.isDrill
          ? 'In this demo $who can see it here. In a drill nobody is called: read through what '
                'comes next.'
          : 'Call 112, then send the message. In this demo $who can see your SOS, but only on '
                'this phone.',
    );
  }
  final by = _lastMove(call)?.byName.split(' ').first;
  return (
    'Nobody is on the way because of this app.',
    '${by == null ? 'The answer' : 'What $by answered'} was written on this phone and is part of '
        'the demo. ${call.isDrill ? 'This is a drill.' : 'A rescue has to be called on 112.'}',
  );
}

/// Written by the person who called. Somebody who is not signed in has no name to
/// go by, and nobody but them writes without one.
bool _isOwn(Incident call, IncidentEvent event) =>
    event.byName == call.reporterName ||
    (call.reporterId == guestId && event.byRole == Role.explorer);

/// What they said was wrong, in one tap, before the call or after it.
IncidentKind? reasonOf(Incident call) {
  for (final event in call.events) {
    if (!_isOwn(call, event)) continue;
    for (final kind in IncidentKind.values) {
      if (kind != IncidentKind.sos && event.text.startsWith(kind.label)) return kind;
    }
  }
  return null;
}

/// Closed by the person who raised it, not by somebody else.
bool isSafeByOwnWord(Incident call) => switch (_lastMove(call)) {
  final last? when !call.isOpen => _isOwn(call, last),
  _ => false,
};

IncidentEvent? _lastMove(Incident call) =>
    call.events.where((event) => event.status == call.status).lastOrNull;

/// When a call reached [status], if it has.
DateTime? reachedAt(Incident call, IncidentStatus status) =>
    call.events.where((event) => event.status == status).lastOrNull?.at;

/// What others wrote, newest first. Steps without words of their own are on the
/// road already.
List<IncidentEvent> repliesTo(Incident call) => [
  for (final event in call.events.reversed)
    if (!_isOwn(call, event) && event.text != event.status?.label) event,
];
