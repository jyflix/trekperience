import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/search_field.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'app_switches.dart';
import 'flag_band.dart';
import 'flag_words.dart';
import 'trek_switches.dart';

/// Opens and closes parts of the app, and takes treks off the list.
class ControlsScreen extends ConsumerStatefulWidget {
  const ControlsScreen({super.key});

  @override
  ConsumerState<ControlsScreen> createState() => _ControlsScreenState();
}

class _ControlsScreenState extends ConsumerState<ControlsScreen> {
  final _text = TextEditingController();
  bool _treks = false;

  /// The ones that were paused when the list was opened. They stand first, and
  /// nothing moves from under a finger while it is being switched.
  Set<String> _first = const {};

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(treksProvider);
    final paused = all.where((trek) => trek.status == TrekStatus.paused).length;
    final found = listedTreks(all, typed: _text.text, first: _first);
    return TrailPage(
      title: 'Controls',
      lede: 'Every change holds at once, for everyone.',
      children: [
        FlagBands(
          only: const [PlatformFlag.drill],
          action: ('End the drill', () => flipFlag(context, ref, PlatformFlag.drill)),
        ),
        Segments(
          options: {false: 'The app', true: paused == 0 ? 'Treks' : 'Treks, $paused paused'},
          value: _treks,
          onChanged: (treks) => setState(() {
            _treks = treks;
            _first = {
              for (final trek in all)
                if (trek.status == TrekStatus.paused) trek.id,
            };
          }),
        ),
        SizedBox(height: _treks ? 20 : 30),
        if (!_treks)
          const AppSwitches()
        else ...[
          SearchField(controller: _text, hint: 'Trek or state', onChanged: (_) => setState(() {})),
          const SizedBox(height: 14),
          Text(
            'A closure by the authorities stays, whatever you switch here.',
            style: Type.small.soft(context),
          ),
          const SizedBox(height: 8),
          if (found.isEmpty)
            EmptyState(
              title: 'No trek like that',
              message: 'No listed trek has this name or is in this state.',
              action: 'Show all treks',
              onAction: () => setState(_text.clear),
            ),
          for (final trek in found) TrekSwitch(trek, key: ValueKey(trek.id)),
        ],
      ],
    );
  }
}
