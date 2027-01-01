import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/guard.dart';
import '../../data/store/settings.dart';
import '../../domain/domain.dart';

/// Whether this person can add to the campfire right now, and if not, what is
/// in the way. Reading is open to everyone in every case.
enum Voice {
  open,

  /// The admin has closed the campfire for everybody.
  closed,

  /// An explorer who has not finished the four steps.
  notReady,

  /// This one account is paused.
  paused,
}

final voiceProvider = Provider<Voice>((ref) {
  final guard = ref.watch(guardProvider);
  if (guard.user?.suspended ?? false) return Voice.paused;
  if (!ref.watch(flagsProvider).campfireOpen) return Voice.closed;
  return guard.can(Permission.postStories) ? Voice.open : Voice.notReady;
});

/// How many of the four steps to Member this person has taken.
final stepsDoneProvider = Provider<int>((ref) {
  final user = ref.watch(guardProvider).user;
  return user == null ? 0 : TrailReady.of(user).done;
});

/// True when this person may go ahead. Otherwise says why not, and what would
/// change that.
bool mayAdd(BuildContext context, WidgetRef ref) {
  switch (ref.read(voiceProvider)) {
    case Voice.open:
      return true;
    case Voice.closed:
      showToast(context, 'The campfire is closed for now. You can still read.');
    case Voice.paused:
      showToast(context, 'Your account is paused. You can still read.');
    case Voice.notReady:
      _showSteps(context);
  }
  return false;
}

Future<void> _showSteps(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'This opens when you are trail-ready',
  builder: (_) => _Steps(onGo: () => context.push(Routes.trailReady)),
);

class _Steps extends ConsumerWidget {
  const _Steps({required this.onGo});

  final VoidCallback onGo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(guardProvider).user;
    final ready = user == null ? null : TrailReady.of(user);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'People here go walking together, so everyone who writes or joins a plan has done '
          'four short steps first.',
          style: Type.body.soft(context),
        ),
        const SizedBox(height: 14),
        for (final (done, step) in [
          (ready?.profile ?? false, 'Your name, phone and city'),
          (ready?.emergency ?? false, 'Someone to call in an emergency'),
          (ready?.health ?? false, 'A health note'),
          (ready?.id ?? false, 'Which photo ID you carry'),
        ])
          _Step(step, done: done),
        const SizedBox(height: 18),
        SunButton(
          label: 'Finish the steps',
          onPressed: () {
            Navigator.of(context).pop();
            onGo();
          },
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.text, {required this.done});

  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      label: '$text, ${done ? 'done' : 'not done yet'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 23,
              color: done ? c.good : c.inkFaint,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Text(
                text,
                style: done ? Type.body.soft(context) : Type.bodyStrong.ink(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What to say about the steps in one line.
String stepsLine(int done) =>
    done == 0 ? 'Four short trail-ready steps come first' : '$done of 4 trail-ready steps done';
