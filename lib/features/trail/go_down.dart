import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/heights.dart';
import '../../common/units.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/live/live_trek.dart';
import '../../data/store/clock.dart';
import '../../data/store/incidents.dart';
import '../../domain/domain.dart';
import 'sos_words.dart';
import 'symptom_check.dart';

/// Nothing to weigh up any more: down, now, and with somebody.
class GoDown extends ConsumerWidget {
  const GoDown({required this.flag, required this.score, super.key});

  /// What the sign they saw can be. Null when it was the score that said so.
  final RedFlag? flag;
  final LakeLouise? score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flag = this.flag;
    final calls = [
      HeightText(
        flag?.act ?? score!.advice,
        style: Type.title.copyWith(height: 1.35, color: context.palette.ink),
      ),
      const SizedBox(height: 14),
      Text(Safety.redFlagAct, style: Type.body.ink(context)),
      const SizedBox(height: 20),
      TellLeader(
        severity: Severity.critical,
        note: flag == null ? noteOf(score!) : 'Signs of ${flag.name}, ${flag.what.toLowerCase()}.',
      ),
      QuietButton(
        label: 'Call for help in the app',
        icon: Icons.sos_rounded,
        danger: true,
        expand: true,
        onPressed: () => context.push(Routes.sos),
      ),
      const SizedBox(height: 10),
      QuietButton(
        label: 'All helplines',
        icon: Icons.call_outlined,
        expand: true,
        onPressed: () => context.push(Routes.helplines),
      ),
      if (flag != null) ...[
        const SizedBox(height: 26),
        Text('What it can be', style: Type.heading.ink(context)),
        const SizedBox(height: 2),
        Text('${flag.what} (${flag.name}).', style: Type.body.soft(context)),
      ],
      const SizedBox(height: 18),
      Text(Safety.medicine, style: Type.small.soft(context)),
      const SizedBox(height: 10),
      Text(Safety.symptomCheckIsNot, style: Type.small.soft(context)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text('Go down now', style: Type.hero.copyWith(color: context.palette.danger)),
        ),
        const SizedBox(height: 10),
        ...Ascend.all(calls, from: 1),
      ],
    );
  }
}

/// "Symptom check 5 of 12: head 2, stomach 1, tired or weak 2."
String noteOf(LakeLouise score) {
  final parts = [
    for (final question in Question.values)
      if (question.of(score) > 0) '${question.name.toLowerCase()} ${question.of(score)}',
  ];
  return 'Symptom check ${score.total} of 12${parts.isEmpty ? '' : ': ${parts.join(', ')}'}.';
}

/// The report this person has already sent to their leader with this note.
final toldProvider = Provider.family<Incident?, String>((ref, note) {
  for (final incident in ref.watch(visibleIncidentsProvider)) {
    if (incident.isOpen && incident.kind == IncidentKind.altitude && incident.note == note) {
      return incident;
    }
  }
  return null;
});

/// Puts it in front of the leader of today's batch. Takes no room without one.
class TellLeader extends ConsumerWidget {
  const TellLeader({required this.severity, required this.note, super.key});

  final Severity severity;
  final String note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leader = ref.watch(myLeaderProvider);
    if (leader == null) return const SizedBox.shrink();
    final told = ref.watch(toldProvider(note));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: told == null
          ? QuietButton(
              label: 'Tell ${leader.firstName}',
              icon: Icons.campaign_rounded,
              expand: true,
              onPressed: () => tellLeader(context, ref, severity: severity, note: note),
            )
          : Panel(
              color: context.palette.goodWash,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TrailRow(
                icon: Icons.check_rounded,
                title: '${leader.firstName} can see it in the app',
                detail: 'In this demo that is on this phone. Tell them in person too.',
                onTap: () => context.push(Routes.incident(told.id)),
              ),
            ),
    );
  }
}

void tellLeader(
  BuildContext context,
  WidgetRef ref, {
  required Severity severity,
  required String note,
}) {
  final live = ref.read(myLiveTrekProvider);
  // A walk that was paused hours ago no longer knows where they are.
  final at = Whereabouts.of(
    live: live,
    now: ref.read(clockProvider)(),
    fix: live.simulated ? null : live.fix,
  );
  attempt(
    context,
    () => ref
        .read(incidentsProvider.notifier)
        .raise(
          kind: IncidentKind.altitude,
          severity: severity,
          lat: at.fix?.lat,
          lng: at.fix?.lng,
          positionAt: at.fix?.at,
          positionWithinM: at.fix?.accuracyM.ceil(),
          altitudeM: at.heightM,
          note: note,
        ),
  );
}

/// The height a check was made at, when a walk was being tracked.
String placeOf(WidgetRef ref, SymptomCheck check) =>
    check.altitudeM == null ? '' : ', at ${ref.altitude(check.altitudeM!)}';
