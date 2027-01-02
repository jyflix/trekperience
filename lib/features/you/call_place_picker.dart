import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/treks.dart';
import 'call_board.dart';

/// Every state that has numbers of its own, and a field that also knows treks
/// and districts: on the mountain the trek is what people can name.
class CallPlacePicker extends ConsumerStatefulWidget {
  const CallPlacePicker({required this.onPick, super.key});

  final ValueChanged<CallPlace> onPick;

  @override
  ConsumerState<CallPlacePicker> createState() => _CallPlacePickerState();
}

class _CallPlacePickerState extends ConsumerState<CallPlacePicker> {
  String _typed = '';

  @override
  Widget build(BuildContext context) {
    final treks = ref.watch(liveTreksProvider);
    final found = findCallPlaces(_typed, treks);
    // Nobody is sent away with nothing: then all the states are there to pick.
    final places = found.isEmpty ? findCallPlaces('', treks) : found;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entry(
          label: 'State, trek or district',
          hint: 'Goechala, Kullu, Kerala',
          action: TextInputAction.search,
          roomBelow: 200,
          onChanged: (typed) => setState(() => _typed = typed),
          onSubmitted: (_) {
            if (found.length == 1) widget.onPick(found.single);
          },
        ),
        const SizedBox(height: 10),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'We do not know that place. Call 112, it works in every state, or pick the state:',
              style: Type.body.copyWith(color: context.palette.ink),
            ),
          ),
        for (final (i, place) in places.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
          TrailRow(
            title: place.trek?.name ?? place.district ?? place.state,
            detail: place.why.isEmpty ? null : place.why,
            onTap: () => widget.onPick(place),
          ),
        ],
      ],
    );
  }
}
