import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'access.dart';
import 'byline.dart';
import 'draft.dart';
import 'ride.dart';
import 'ticket.dart';
import 'word_pill.dart';
import 'writing.dart';

/// The post itself, as it will look in the feed, except that it can still be
/// written on.
class ComposeCard extends ConsumerWidget {
  const ComposeCard({
    required this.draft,
    required this.words,
    required this.typing,
    required this.picture,
    required this.onPickTrek,
    required this.onPickCity,
    required this.onPickDate,
    required this.onPlan,
    super.key,
  });

  final Draft draft;
  final TextEditingController words;
  final FocusNode typing;

  /// The desk where the picture of a story is made.
  final Widget picture;
  final VoidCallback onPickTrek;
  final VoidCallback onPickCity;
  final VoidCallback onPickDate;
  final ValueChanged<BuddyPlan> onPlan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final byline = Byline(authorId: me?.id ?? '', at: ref.watch(clockProvider)());
    final card = switch (draft.kind) {
      PostKind.story => DecoratedBox(
        decoration: BoxDecoration(color: context.palette.surface, borderRadius: Corners.cardAll),
        child: ClipRRect(
          borderRadius: Corners.cardAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              picture,
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    byline,
                    const SizedBox(height: 13),
                    _field(context, 'What should the next group know?', Type.body),
                    const SizedBox(height: 16),
                    PillSentence(['It happened on', _trek('a trek')]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      PostKind.question => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          byline,
          const SizedBox(height: 15),
          _field(
            context,
            'What do you want to know?',
            Type.title.copyWith(fontSize: 23, height: 1.22),
          ),
          const SizedBox(height: 22),
          PillSentence(['It is about', _trek('any trek')]),
        ],
      ),
      PostKind.buddy => _plan(context, me, byline),
    };
    return Semantics(container: true, explicitChildNodes: true, child: card);
  }

  Widget _plan(BuildContext context, AppUser? me, Widget byline) {
    final plan = draft.plan;
    return TicketPaper(
      stub: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 176,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(Corners.card)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Ride(
                    mode: plan.mode,
                    seats: plan.seats + 1,
                    riders: [if (me != null) (id: me.id, role: me.role, me: true)],
                    scene: draft.trek?.scene ?? somewhere,
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    height: RidgeEdge.height,
                    child: RidgeEdge(color: context.palette.surface),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Segments(
                  options: {for (final mode in BuddyPlan.modes) mode: mode},
                  value: plan.mode,
                  onChanged: (mode) => onPlan(plan.but(mode: mode)),
                ),
                const SizedBox(height: 18),
                PillSentence([
                  'From',
                  WordPill(
                    plan.fromCity.isEmpty ? 'which city?' : plan.fromCity,
                    label: 'From ${plan.fromCity.isEmpty ? 'which city' : plan.fromCity}',
                    picked: plan.fromCity.isNotEmpty,
                    onTap: onPickCity,
                  ),
                  'to',
                  _trek('which trek?'),
                  'on',
                  WordPill(
                    Format.day(plan.date),
                    label: 'On ${Format.day(plan.date)}',
                    picked: true,
                    onTap: onPickDate,
                  ),
                  'with room for',
                  CountStepper(
                    label: 'Free seats',
                    value: plan.seats,
                    min: 1,
                    max: 6,
                    onChanged: (seats) => onPlan(plan.but(seats: seats)),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Grow(
              duration: Motion.settle,
              child: draft.trek == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: AccessTag(draft.trek!.id, note: true),
                    ),
            ),
            byline,
            const SizedBox(height: 13),
            _field(context, 'Where will you meet? What else should they know?', Type.body),
          ],
        ),
      ),
    );
  }

  Widget _trek(String otherwise) => WordPill(
    draft.trek?.name ?? otherwise,
    label: draft.trek == null ? 'Choose the trek' : 'Trek: ${draft.trek!.name}',
    picked: draft.trek != null,
    onTap: onPickTrek,
  );

  Widget _field(BuildContext context, String hint, TextStyle style) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // A node of its own, or the words around it are read out as its name.
      Semantics(
        container: true,
        label: hint,
        child: TextField(
          controller: words,
          focusNode: typing,
          minLines: 3,
          maxLines: null,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(postLimit)],
          scrollPadding: const EdgeInsets.all(90),
          style: style.ink(context),
          decoration: InputDecoration(
            isCollapsed: true,
            contentPadding: EdgeInsets.zero,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hint: ExcludeSemantics(child: Text(hint, maxLines: 3, style: style.faint(context))),
          ),
        ),
      ),
      WritingNote(words: words, limit: postLimit, padding: const EdgeInsets.only(top: 8)),
    ],
  );
}
