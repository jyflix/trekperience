import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/access_look.dart';
import '../../common/heights.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';

/// Whether the trail can be walked at all, as far as anyone knew on the day it
/// was checked.
///
/// The notes are long because the situation usually is. What decides comes
/// first, and the rest is one tap away.
class AccessPanel extends StatefulWidget {
  const AccessPanel({required this.trek, required this.month, super.key});

  final Trek trek;

  /// The current month, 1 to 12.
  final int month;

  @override
  State<AccessPanel> createState() => _AccessPanelState();
}

class _AccessPanelState extends State<AccessPanel> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final trek = widget.trek;
    final look = accessLook(trek, month: widget.month);
    final (wash, colour) = look.tone.of(c);
    // Large areas of colour are kept for the trails that say no.
    final loud = look.tone == Tone.danger || look.tone == Tone.warn;
    final note = splitNote(trek.accessNote);
    return Panel(
      color: loud ? wash : c.surface,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(look.icon, size: 22, color: colour),
              const SizedBox(width: 9),
              Expanded(child: Text(look.words, style: Type.heading.tint(loud ? colour : c.ink))),
            ],
          ),
          if (note.lead.isNotEmpty) ...[
            const SizedBox(height: 8),
            Grow(
              duration: Motion.settle,
              child: HeightText(_all ? trek.accessNote : note.lead, style: Type.body.ink(context)),
            ),
          ],
          const SizedBox(height: 8),
          Text(_checked, style: Type.small.soft(context)),
          Wrap(
            spacing: 22,
            children: [
              if (note.rest.isNotEmpty)
                TextAction(
                  label: _all ? 'Show less' : 'Read all',
                  onTap: () => setState(() => _all = !_all),
                ),
              if (trek.permits.isNotEmpty && !trek.isClosed)
                TextAction(
                  label: 'Permits you need',
                  onTap: () => context.push(Routes.permits(trek.id)),
                ),
              if (note.rest.isEmpty && (trek.permits.isEmpty || trek.isClosed))
                const SizedBox(height: 8),
            ],
          ),
        ],
      ),
    );
  }

  String get _checked {
    final on = DateTime.tryParse(widget.trek.checkedOn);
    const again = 'Things change, so ask again before you travel.';
    return on == null ? again : 'Checked on ${Format.date(on)}. $again';
  }
}

/// "Closed for now. Checked on 1 Jan 2027." Where there is no room for the
/// whole panel but someone could still start planning.
String accessInShort(Trek trek, {int? month}) {
  final on = DateTime.tryParse(trek.checkedOn);
  return [
    '${accessLook(trek, month: month).words}.',
    if (on != null) 'Checked on ${Format.date(on)}.',
  ].join(' ');
}

/// A small link in the running text of a panel.
class TextAction extends StatelessWidget {
  const TextAction({required this.label, required this.onTap, this.icon, super.key});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.ink;
    return Pressable(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: Type.label
                    .tint(color)
                    .copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: color.withValues(alpha: .35),
                      decorationThickness: 1.4,
                    ),
              ),
            ),
            if (icon != null) ...[const SizedBox(width: 5), Icon(icon, size: 18, color: color)],
          ],
        ),
      ),
    );
  }
}
