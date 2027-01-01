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
    final words = _query.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    final treks = [
      for (final t in ref.watch(liveTreksProvider))
        if ((widget.where?.call(t) ?? true) && words.every(t.searchText.contains)) t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          style: Type.body.ink(context),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Name, region or state',
            prefixIcon: const Icon(Icons.search_rounded),
            fillColor: context.palette.sunken,
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: Motion.quick,
          transitionBuilder: plainFade,
          child: treks.isEmpty
              ? Padding(
                  key: const ValueKey('none'),
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text('No trek matches that.', style: Type.body.soft(context)),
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
