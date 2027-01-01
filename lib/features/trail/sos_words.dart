import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final out = trip.batch.status == BatchStatus.onTrail && !trip.booking.isCancelled;
    if (out && leader != null && leader != me) return ref.watch(userByIdProvider(leader));
  }
  return null;
});

/// What is known about where somebody is when they call for help. What is not
/// known stays null: a rescue sent to a guess is worse than one that has to ask.
@immutable
class Whereabouts {
  const Whereabouts({this.trek, this.stretch, this.heightM, this.fix});

  /// [trek] is the one the call is filed under, if any. A simulated walk says
  /// nothing about where the phone is, so it adds nothing here.
  factory Whereabouts.of({required LiveTrek live, Trek? trek, Fix? fix}) {
    final real = live.isOn && !live.simulated;
    final walked = real && trek != null && live.trekId == trek.id;
    return Whereabouts(
      trek: trek,
      stretch: walked ? _stretch(live, trek) : null,
      heightM: real && live.altitudeM > 0 ? live.altitudeM : fix?.altitudeM?.round(),
      fix: fix,
    );
  }

  final Trek? trek;

  /// The part of the route they are on, going by the distance walked.
  final String? stretch;
  final int? heightM;
  final Fix? fix;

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

  /// Five decimals are about a metre.
  String? get coordinates =>
      fix == null ? null : '${fix!.lat.toStringAsFixed(5)}, ${fix!.lng.toStringAsFixed(5)}';

  /// How far the position can be trusted, and how old it is.
  String? get accuracy =>
      fix == null ? null : 'Within ${fix!.accuracyM.ceil()} m, found at ${Format.time(fix!.at)}';
}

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
  if (isDrill) 'DRILL. This is a practice, not an emergency.',
  'SOS. I need help.${reason == null ? '' : ' $reason.'}',
  ?name,
  if (at.region case final region?) 'On the trek $region',
  ?at.stretch,
  if (at.heightM case final height?) 'Height about ${Format.altitude(height, feet: feet)}',
  if (at.fix case final fix?) ...[
    'Position ${at.coordinates}. ${at.accuracy}.',
    'https://www.google.com/maps/search/?api=1&query=${fix.lat.toStringAsFixed(5)},'
        '${fix.lng.toStringAsFixed(5)}',
  ] else
    'My phone has no position.',
  'Written ${Format.day(now)}, ${Format.time(now)}',
].join('\n');

/// What the header says about a call, in the order things happen.
String sosHeadline(Incident call) {
  final by = _lastMove(call)?.byName.split(' ').first;
  return switch (call.status) {
    IncidentStatus.raised => 'Your SOS is out',
    IncidentStatus.acknowledged => by == null ? 'It has been seen' : '$by has seen it',
    IncidentStatus.responding => 'Help is on the way',
    IncidentStatus.resolved => isSafeByOwnWord(call) ? 'You are safe' : 'Your SOS is closed',
  };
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
