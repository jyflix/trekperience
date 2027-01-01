import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/fix_words.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/helplines_data.dart';
import '../../data/seed/people.dart' show isSampleNumber;
import '../../data/store/clock.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'sos_words.dart';

/// The person named as emergency contact, one tap away from a text that is
/// already written. Without one, or with one that the demo made up, the text is
/// still ready for somebody.
class MessageContact extends ConsumerWidget {
  const MessageContact({required this.call, required this.at, super.key});

  final Incident call;
  final Whereabouts at;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final named = ref.watch(currentUserProvider.select((user) => user?.emergency));
    final isMadeUp = named != null && isSampleNumber(named.phone);
    final contact = isMadeUp ? null : named;
    final relation = contact?.relation.toLowerCase() ?? '';
    final who = isMadeUp
        ? '${named.name} is a sample person and cannot be reached.'
        : contact == null
        ? 'You have no emergency contact on file.'
        : relation.isEmpty
        ? ''
        : 'Your $relation.';
    void send() => Outside.sms(
      context,
      contact?.phone ?? '',
      sosMessage(
        at: at,
        now: ref.read(clockProvider)(),
        isDrill: call.isDrill,
        feet: ref.read(settingsProvider).feet,
        name: ref.read(currentUserProvider)?.name,
        reason: reasonOf(call)?.label,
      ),
    );
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: send,
              label: contact == null ? 'Message somebody' : 'Message ${contact.name}, $relation',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Row(
                  children: [
                    Icon(Icons.sms_rounded, size: 30, color: c.ink),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contact == null ? 'Message somebody' : 'Message ${contact.name}',
                            style: Type.heading.ink(context),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${who.isEmpty ? '' : '$who '}The text is ready, you '
                            '${contact == null ? 'choose who gets it' : 'press send'}.',
                            style: Type.small.soft(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (contact != null) ...[
            const SizedBox(width: 10),
            RoundAction(
              icon: Icons.call_rounded,
              label: 'Call ${contact.name}',
              size: 54,
              onPressed: () => Outside.call(context, contact.phone),
            ),
          ],
        ],
      ),
    );
  }
}

/// What to read out to whoever answers. Only what is known, and the gaps are
/// called gaps.
class TellThem extends ConsumerWidget {
  const TellThem({required this.call, required this.at, required this.position, super.key});

  final Incident call;
  final Whereabouts at;

  /// Looks for the phone's position.
  final Widget position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final now = ref.watch(clockProvider)();
    final lines = [
      if (me != null) ('Who', me.name, null),
      if (at.region case final region?) ('Trek', region, null),
      if (at.stretch case final stretch?) ('Where', stretch, 'Going by the distance walked'),
      if (at.heightM case final height?) ('Height', 'About ${ref.altitude(height)}', null),
      (
        'Position',
        at.fix?.coordinates ?? 'Not known',
        at.fix == null ? null : trustIn(at.fix!, now),
      ),
      // Called what it is, so that nobody reads it out as the place to go to.
      if (at.lastFix case final last?)
        ('The phone was last at', last.coordinates, trustIn(last, now)),
      if (me?.bloodGroup case final group?) ('Blood group', group, null),
      if (me != null && me.healthNote.trim().isNotEmpty) ('Health', me.healthNote.trim(), null),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Tell them this', style: Type.title.ink(context))),
              RoundAction(
                icon: Icons.copy_rounded,
                label: 'Copy all of it',
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(
                      text: [
                        // It may be pasted to somebody who knows of no drill.
                        if (call.isDrill) drillWarning,
                        for (final (what, it, more) in lines)
                          '$what: $it${more == null ? '' : '. $more'}',
                      ].join('\n'),
                    ),
                  );
                  showToast(context, 'Copied', icon: Icons.copy_rounded);
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (what, it, more) in lines)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(what, style: Type.small.soft(context)),
                    Text(
                      it,
                      style: what == 'Position' && at.fix != null
                          ? Type.figure(25).ink(context)
                          : Type.heading.ink(context),
                    ),
                    if (more != null) Text(more, style: Type.small.soft(context)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          position,
        ],
      ),
    );
  }
}

/// The next numbers after 112, for the place where the trek is.
class StateHelplines extends StatelessWidget {
  const StateHelplines(this.trek, {super.key});

  final Trek? trek;

  @override
  Widget build(BuildContext context) {
    final trek = this.trek;
    final lines = helplinesFor(
      helplines,
      trek?.state ?? '',
      district: trek?.district,
    ).where((line) => line.number != '112').take(3);
    final checked = Format.date(DateTime.parse(helplinesCheckedOn));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          trek == null ? 'Helplines' : 'Helplines in ${trek.state}',
          action: 'All helplines',
          onAction: () => context.push(Routes.helplines),
        ),
        RowGroup(
          children: [
            for (final line in lines)
              Pressable(
                onTap: () => Outside.call(context, line.number),
                depth: .015,
                label: 'Call ${line.name}, ${line.number}',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 62),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(line.name, style: Type.bodyStrong.ink(context)),
                              const SizedBox(height: 2),
                              Text(line.number, style: Type.figure(21).ink(context)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(Icons.call_rounded, size: 26, color: context.palette.ink),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.sm),
        Text('Numbers checked on $checked', style: Type.small.soft(context)),
      ],
    );
  }
}
