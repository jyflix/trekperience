import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/models/trek.dart';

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
    final (wash, colour) = _tone.of(c);
    // Colour is kept for the trails that say no.
    final loud = _tone == Tone.danger || _tone == Tone.warn;
    final note = splitNote(trek.accessNote);
    return Panel(
      color: loud ? wash : c.surface,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconOf(trek.access), size: 22, color: colour),
              const SizedBox(width: 9),
              Expanded(child: Text(_title, style: Type.heading.tint(loud ? colour : c.ink))),
            ],
          ),
          if (note.lead.isNotEmpty) ...[
            const SizedBox(height: 8),
            AnimatedSize(
              duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
              curve: Motion.ascend,
              alignment: Alignment.topCenter,
              child: Text(_all ? trek.accessNote : note.lead, style: Type.body.ink(context)),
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

  Tone get _tone {
    final trek = widget.trek;
    return switch (trek.access) {
      Access.open => Tone.good,
      Access.permitOnly => Tone.plain,
      Access.seasonal => trek.isInSeason(widget.month) ? Tone.plain : Tone.warn,
      Access.restricted => Tone.warn,
      Access.closed => Tone.danger,
    };
  }

  /// "Seasonal" says little to someone who wants to go this month.
  String get _title {
    final trek = widget.trek;
    if (trek.access != Access.seasonal || trek.isInSeason(widget.month)) return trek.access.label;
    return 'Out of season now';
  }

  String get _checked {
    final on = DateTime.tryParse(widget.trek.checkedOn);
    const again = 'Things change, so ask again before you travel.';
    return on == null ? again : 'Checked on ${Format.date(on)}. $again';
  }
}

IconData iconOf(Access access) => switch (access) {
  Access.open => Icons.check_circle_outline_rounded,
  Access.seasonal => Icons.ac_unit_rounded,
  Access.permitOnly => Icons.description_outlined,
  Access.restricted => Icons.warning_amber_rounded,
  Access.closed => Icons.block_rounded,
};

/// "Closed for now. Checked on 1 Jan 2027." Where there is no room for the
/// whole panel but someone could still start planning.
String accessInShort(Trek trek) {
  final on = DateTime.tryParse(trek.checkedOn);
  return ['${trek.access.label}.', if (on != null) 'Checked on ${Format.date(on)}.'].join(' ');
}

/// Cuts a long note after the sentence that answers the question. A sentence
/// that starts with "But" takes back part of the one before it, so it is never
/// left behind.
({String lead, String rest}) splitNote(String note) {
  const enough = 90;
  for (final end in RegExp(r'[.!?](?=\s+[A-Z0-9])').allMatches(note)) {
    final rest = note.substring(end.end).trimLeft();
    if (end.end < enough || rest.startsWith('But ')) continue;
    return (lead: note.substring(0, end.end), rest: rest);
  }
  return (lead: note, rest: '');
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
