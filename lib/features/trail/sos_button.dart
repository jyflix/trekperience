import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/type.dart';
import '../../core/theme/palette.dart';
import '../../core/ui/layout.dart';
import '../../data/store/incidents.dart';
import '../../domain/domain.dart';

/// Leads to the SOS page from anywhere on the trail tab. A tap here and a
/// three-second hold there make the two deliberate actions an SOS takes.
class SosButton extends StatelessWidget {
  const SosButton({super.key});

  /// Signal red, whatever the theme: it floats over scenery.
  static const color = Color(0xFFC21E3A);

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.push(Routes.sos),
    depth: .08,
    label: 'SOS. Opens the emergency page',
    focusRadius: BorderRadius.circular(23),
    child: Container(
      height: 46,
      constraints: const BoxConstraints(minWidth: 58),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(23)),
      child: Center(
        widthFactor: 1,
        child: Text(
          'SOS',
          textScaler: TextScaler.noScaling,
          style: Type.label.copyWith(color: Colors.white, fontSize: 16.5),
        ),
      ),
    ),
  );
}

/// Says that an SOS of theirs is still open, and leads to it. Takes no room
/// when there is none.
class OpenSosLine extends ConsumerWidget {
  const OpenSosLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sos = ref.watch(mySosProvider);
    if (sos == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        onTap: () => context.push(Routes.sos),
        color: context.palette.dangerWash,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: TrailRow(
          icon: Icons.sos_rounded,
          danger: true,
          title: 'Your SOS is open',
          detail: switch (sos.status) {
            IncidentStatus.raised => 'Nobody has seen it in the app yet. Call 112.',
            IncidentStatus.acknowledged => 'Your leader or the admin has seen it.',
            IncidentStatus.responding || IncidentStatus.resolved => 'Help is on the way.',
          },
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      ),
    );
  }
}
