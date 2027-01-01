import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion/fade.dart';
import '../core/motion/motion.dart';
import '../core/theme/palette.dart';
import '../core/theme/type.dart';
import '../core/ui/layout.dart';
import '../data/store/treks.dart';
import '../domain/domain.dart';
import 'trek_stone.dart';

/// Asks for a trek. Returns null when the sheet is dismissed.
Future<Trek?> pickTrek(
  BuildContext context, {
  String title = 'Choose a trek',
  bool Function(Trek trek)? where,
}) => showTrailSheet<Trek>(context, title: title, tall: true, builder: (_) => _Picker(where));

class _Picker extends ConsumerStatefulWidget {
  const _Picker(this.where);

  final bool Function(Trek trek)? where;

  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = [
      for (final t in ref.watch(liveTreksProvider))
        if (widget.where?.call(t) ?? true) t,
    ];
    final treks = [
      for (final t in all)
        if (trekAnswers(t, _query)) t,
    ];
    final near = treks.isEmpty ? nearestName(all, _query) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          style: Type.body.ink(context),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Name, town or state',
            prefixIcon: const Icon(Icons.search_rounded),
            fillColor: context.palette.sunken,
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: Motion.quick,
          transitionBuilder: plainFade,
          child: treks.isEmpty
              ? Column(
                  key: ValueKey(near?.id),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 24, bottom: near == null ? 32 : 8),
                      child: Text(
                        near == null
                            ? 'No trek matches that.'
                            : 'Nothing by that name. Did you mean',
                        style: Type.body.soft(context),
                      ),
                    ),
                    if (near != null)
                      TrekLine(trek: near, onTap: () => Navigator.of(context).pop(near)),
                  ],
                )
              : Column(
                  key: ValueKey(treks.length),
                  children: [
                    for (final t in treks)
                      TrekLine(trek: t, onTap: () => Navigator.of(context).pop(t)),
                  ],
                ),
        ),
      ],
    );
  }
}
