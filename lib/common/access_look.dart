import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui/controls.dart';
import '../data/store/clock.dart';
import '../domain/domain.dart';

/// How the state of a trail looks: one colour, one sign and one word for it,
/// the same wherever it stands.
typedef AccessLook = ({Tone tone, IconData icon, String words});

/// The look of [trek]'s access. With a [month] (1 to 12) a seasonal trail says
/// when that is not its season, because "Seasonal" tells nobody whether to go
/// now, and one whose note warns of avalanches says so in the months they fall.
AccessLook accessLook(Trek trek, {int? month}) {
  final access = trek.access;
  if (access == Access.seasonal && month != null && !trek.isInSeason(month)) {
    return (tone: Tone.warn, icon: Icons.event_busy_outlined, words: 'Out of season now');
  }
  final canBeWalked = access != Access.closed && access != Access.restricted;
  if (canBeWalked && month != null && avalancheAlert(trek, month)) {
    return (tone: Tone.warn, icon: Icons.warning_amber_rounded, words: 'Avalanche danger');
  }
  final (tone, icon) = switch (access) {
    Access.closed => (Tone.danger, Icons.block_rounded),
    Access.restricted => (Tone.warn, Icons.warning_amber_rounded),
    Access.permitOnly => (Tone.info, Icons.assignment_outlined),
    // Open is not the same as safe, so it gets no green and no tick.
    Access.open || Access.seasonal => (Tone.plain, Icons.signpost_outlined),
  };
  return (tone: tone, icon: icon, words: access.label);
}

/// That look as a small sign, for today.
class AccessSign extends ConsumerWidget {
  const AccessSign(this.trek, {super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = accessLook(trek, month: ref.watch(todayProvider).month);
    return Tag(look.words, tone: look.tone, icon: look.icon);
  }
}
