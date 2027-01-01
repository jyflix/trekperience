import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show toBeginningOfSentenceCase;
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/open_route.dart';
import '../../common/weather_glyph.dart';
import '../../common/weather_verdict.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/util/format.dart';
import '../../data/store/headcounts.dart';
import '../../data/store/incidents.dart';
import '../../data/store/users.dart';
import '../../data/weather/trek_window.dart';
import '../../data/weather/weather.dart';
import '../../data/weather/weather_provider.dart';
import '../../domain/domain.dart';
import 'batch_turns.dart';
import 'health_rounds.dart';
import 'leader_batches.dart';
import 'next_step.dart';
import 'protocols.dart';
import 'raise_sheet.dart';

/// The one thing to do now, in large type, with the only yellow on the screen.
class NextStepBlock extends ConsumerWidget {
  const NextStepBlock(this.step, this.batch, {super.key});

  final NextStep step;
  final Batch batch;

  void _go(BuildContext context, WidgetRef ref, NextStep step) {
    switch ((step.kind, step.route)) {
      case (StepKind.setOff, _):
        askToSetOff(context, batch);
      case (StepKind.finish, _):
        askToClose(context, batch);
      case (StepKind.raise, _):
        raiseLost(
          context,
          batch: batch,
          people: [for (final entry in ref.read(uncalledProvider(batch.id))) entry.participant],
          at: ref.read(batchHeadcountsProvider(batch.id)).first.at,
        );
      case (_, final route?):
        openRoute(context, route);
      case _:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = step.action;
    return Grow(
      child: Column(
        key: ValueKey(step.title),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(step.title, style: Type.display.ink(context))),
          const SizedBox(height: 8),
          Text(step.why, style: Type.body.soft(context)),
          if (action != null) ...[
            const SizedBox(height: 18),
            // While they walk there is nothing that has to be done.
            if (step.kind == StepKind.walk)
              QuietButton(label: action, onPressed: () => _go(context, ref, step))
            else
              SunButton(
                label: action,
                danger: step.kind == StepKind.answer,
                onPressed: () => _go(context, ref, step),
              ),
            if (step.orElse case final other?) ...[
              const SizedBox(height: 10),
              QuietButton(
                label: other.action!,
                expand: true,
                onPressed: () => _go(context, ref, other),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// An incident on this batch that is still open.
class OpenIncidentRow extends ConsumerWidget {
  const OpenIncidentRow({required this.incident, required this.now, super.key});

  final Incident incident;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)?.id ?? guestId;
    final isMine = !incident.isAboutOthers && incident.reporterId == me;
    final state = switch (incident.status) {
      IncidentStatus.raised => 'not answered yet',
      final status => status.label.toLowerCase(),
    };
    final (wash, ink) = Tone.danger.of(context.palette);
    return TrailRow(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: wash, shape: BoxShape.circle),
        child: Icon(incident.kind.icon, size: 23, color: ink),
      ),
      title: '${incident.isDrill ? 'Drill: ' : ''}${incident.kind.label}',
      detail: toBeginningOfSentenceCase(
        '${isMine ? '' : '${incident.who}, '}$state, raised '
        '${Format.ago(incident.createdAt, now)}',
      ),
      onTap: () => context.push(Routes.incident(incident.id)),
    );
  }
}

/// The people to keep an eye on, with what was measured and when.
class WatchRow extends StatelessWidget {
  const WatchRow({required this.one, required this.now, required this.onTap, super.key});

  final Checkup one;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final last = one.now ?? one.before;
    return TrailRow(
      leading: Avatar(initials: initialsOf(one.person.name), role: Role.member, size: 44),
      title: one.person.name,
      detail: last == null ? null : '${flagLine(last)}, ${Format.ago(last.at, now)}',
      onTap: onTap,
    );
  }
}

/// "HG" for Harpreet Gill. Participants are not accounts, so they bring only a
/// name.
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.first.isEmpty) return '?';
  return words.length == 1
      ? words.first[0].toUpperCase()
      : (words.first[0] + words.last[0]).toUpperCase();
}

/// Whether the day is fit for it, in a line, with where that comes from. Opens
/// the trek's weather.
class WeatherLine extends ConsumerWidget {
  const WeatherLine(this.trek, {required this.now, super.key});

  final Trek trek;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(weatherProvider(trek.id)).value;
    if (report == null) return const SizedBox(height: 84);
    final c = context.palette;
    final day = report.dayOn(now) ?? report.today;
    final window = trekWindow(report, trek, on: day);
    final (:words, :verdict) = verdictInWords(report, trek, window, day: day);
    final range =
        '${Format.degrees(day.minC)} to ${Format.degrees(day.maxC)}, sunset ${Format.time(day.sunset)}.';
    // A usual January says nothing about today, so without a forecast there is
    // no verdict to give.
    final (_, tone) = switch (verdict) {
      _ when !report.isLive => Tone.plain,
      Verdict.good => Tone.good,
      Verdict.care => Tone.warn,
      Verdict.avoid => Tone.danger,
    }.of(c);
    return Pressable(
      onTap: () => context.push(Routes.weather(trek.id)),
      depth: .012,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WeatherGlyph(day.kind, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    !report.isLive
                        ? 'No forecast yet'
                        : words.endsWith('weather')
                        ? words
                        : 'Weather: ${words.toLowerCase()}',
                    style: Type.heading.copyWith(color: report.isLive ? tone : c.ink),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (avalancheAlert(trek, now.month)) 'There is avalanche danger.',
                      if (report.isLive) ...[
                        range,
                        ...window.reasons.take(2),
                      ] else
                        'Usual for ${Format.month(now.month)}: $range',
                    ].join(' '),
                    style: Type.body.ink(context),
                  ),
                  const SizedBox(height: 5),
                  Text(weatherSource(report, now), style: Type.small.soft(context)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon(Icons.chevron_right_rounded, color: c.inkFaint, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where a report comes from and how old it is. Shown with every one.
String weatherSource(WeatherReport report, DateTime now) => report.isLive
    ? 'Forecast from ${Format.ago(report.fetchedAt, now)}.'
    : 'Typical for ${Format.month(now.month)}. Not a forecast.';
