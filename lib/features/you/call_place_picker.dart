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
    final places = findCallPlaces(_typed, ref.watch(liveTreksProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entry(
          label: 'State, trek or district',
          hint: 'Goechala, Kullu, Kerala',
          action: TextInputAction.search,
          onChanged: (typed) => setState(() => _typed = typed),
          onSubmitted: (_) {
            if (places.length == 1) widget.onPick(places.single);
          },
        ),
        const SizedBox(height: 10),
        if (places.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'No numbers listed for that. 112 works in every state.',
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
