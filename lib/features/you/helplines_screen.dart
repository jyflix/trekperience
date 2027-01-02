import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/ascend.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/helplines_data.dart';
import 'call_board.dart';
import 'call_lines.dart';
import 'call_place_picker.dart';
import 'call_sign.dart';

/// Who to call. For someone who may be hurt, frightened, in gloves and not
/// signed in: 112 first and always in reach, then the numbers of the state
/// they are in, then everything else.
class HelplinesScreen extends ConsumerStatefulWidget {
  const HelplinesScreen({super.key});

  @override
  ConsumerState<HelplinesScreen> createState() => _HelplinesScreenState();
}

class _HelplinesScreenState extends ConsumerState<HelplinesScreen> {
  final _page = ScrollController();

  /// What they picked themselves. Until then it follows their trek.
  CallPlace? _picked;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _pick(CallPlace place) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _picked = place);
  }

  Future<void> _change() async {
    final place = await showTrailSheet<CallPlace>(
      context,
      title: 'Where is help needed?',
      tall: true,
      builder: (sheet) => CallPlacePicker(onPick: (place) => Navigator.pop(sheet, place)),
    );
    if (place != null && mounted) _pick(place);
  }

  @override
  Widget build(BuildContext context) {
    final place = _picked ?? ref.watch(callPlaceProvider);
    final board = CallBoard.of(place);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      // The page runs on under it: it is there only once the sign at the top has gone.
      // Over the keyboard it always is, and the page ends above it, or the field
      // could lie behind both.
      extendBody: !typing,
      bottomNavigationBar: CallDock(page: _page, stays: typing),
      body: CustomScrollView(
        controller: _page,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          const CallSign(),
          SliverPadding(
            // Room for the dock.
            padding: Space.pageOf(context).copyWith(top: 8, bottom: bottom + 110),
            sliver: SliverList.list(
              children: Ascend.all([
                QuickCalls(board.quick),
                _AmbulanceNote(board),
                if (place == null)
                  _WhereNow(onPick: _pick)
                else
                  AnimatedSwitcher(
                    duration: Motion.base,
                    transitionBuilder: plainFade,
                    layoutBuilder: (now, before) => now ?? const SizedBox.shrink(),
                    child: _State(
                      key: ValueKey((place.state, place.district)),
                      place: place,
                      board: board,
                      onChange: _change,
                      onAll: () => _pick(CallPlace(place.state)),
                    ),
                  ),
                const SectionTitle('Anywhere in India'),
                RowGroup(children: [for (final line in board.india) CallLine(line)]),
                const _Checked(),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// 108 is not an ambulance everywhere. That belongs right under the number.
class _AmbulanceNote extends StatelessWidget {
  const _AmbulanceNote(this.board);

  final CallBoard board;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text('Ambulance: ${board.quick.first.detail}', style: Type.small.soft(context)),
  );
}

class _WhereNow extends StatelessWidget {
  const _WhereNow({required this.onPick});

  final ValueChanged<CallPlace> onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle('Where are you?'),
      Panel(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
        child: CallPlacePicker(onPick: onPick),
      ),
    ],
  );
}

class _State extends StatelessWidget {
  const _State({
    required this.place,
    required this.board,
    required this.onChange,
    required this.onAll,
    super.key,
  });

  final CallPlace place;
  final CallBoard board;
  final VoidCallback onChange;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    // For a place that was searched for, `why` only repeats where it is.
    final why = place.why.endsWith('.') && place.trek != null
        ? place.why
        : place.district == null
        ? null
        : '${place.district} district';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          place.state,
          action: 'Another place',
          onAction: onChange,
          padding: EdgeInsets.only(top: 30, bottom: why == null ? 12 : 4),
        ),
        if (why != null) ...[Text(why, style: Type.body.soft(context)), const SizedBox(height: 12)],
        if (board.local.isEmpty)
          Panel(
            child: Text(
              'No numbers listed for ${place.state}. Call 112, it works here too.',
              style: Type.body.ink(context),
            ),
          )
        else
          RowGroup(
            children: [
              for (final line in board.local) CallLine(line),
              if (board.elsewhere > 0)
                TrailRow(
                  title: 'Other districts',
                  detail: Format.plural(board.elsewhere, 'more control room'),
                  icon: Icons.unfold_more_rounded,
                  trailing: const SizedBox.shrink(),
                  onTap: onAll,
                ),
            ],
          ),
      ],
    );
  }
}

class _Checked extends StatelessWidget {
  const _Checked();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tag(
          'Checked on ${Format.date(DateTime.parse(helplinesCheckedOn))}',
          icon: Icons.fact_check_outlined,
        ),
        const SizedBox(height: 10),
        Text(
          'Numbers change. If one does not answer, call 112. This list works without internet. '
          'Hold a number to copy it.',
          style: Type.small.copyWith(color: context.palette.inkSoft),
        ),
      ],
    ),
  );
}
