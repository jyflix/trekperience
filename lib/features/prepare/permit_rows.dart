import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/rules_data.dart';
import '../../domain/domain.dart';
import 'permit_check.dart';
import 'tick_mark.dart';

/// One paper to sort out: what it is called, where it comes from, and what
/// people who got theirs had to bring.
class PermitRow extends StatelessWidget {
  const PermitRow({required this.ask, required this.done, required this.onToggle, super.key});

  final PermitAsk ask;
  final bool done;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Semantics(
            checked: done,
            child: Pressable(
              onTap: onToggle,
              depth: .012,
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: Motion.base,
                            style: Type.heading.copyWith(color: done ? c.inkSoft : c.ink),
                            child: Text(ask.name),
                          ),
                          const SizedBox(height: 5),
                          Text(ask.permit.where, style: Type.smallStrong.ink(context)),
                          if (ask.permit.note.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(ask.permit.note, style: Type.small.soft(context)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Column(
                      children: [
                        TickMark(done),
                        const SizedBox(height: 5),
                        ExcludeSemantics(
                          child: Text(done ? 'Sorted' : 'To do', style: Type.caption.soft(context)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (ask.site case final site?)
          TextLink(
            icon: Icons.open_in_new_rounded,
            label: 'Open $site',
            onTap: () => Outside.web(context, 'https://$site'),
          ),
        if (ask.phone case final phone?)
          TextLink(
            icon: Icons.call_rounded,
            label: 'Call $phone',
            detail: 'The number given for ${ask.name}',
            onTap: () => Outside.call(context, phone),
          ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// A link that leaves the app, quiet enough to stand in a run of text.
class TextLink extends StatelessWidget {
  const TextLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    super.key,
  });

  final IconData icon;
  final String label;

  /// Read out after the label, for links that need a little more said.
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: detail == null ? label : '$label. $detail',
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: context.palette.sunInk),
          const SizedBox(width: 9),
          Flexible(child: Text(label, style: Type.smallStrong.tint(context.palette.sunInk))),
        ],
      ),
    ),
  );
}

/// A long text that starts with its first lines, and says so.
class LongNote extends StatefulWidget {
  const LongNote(this.text, {this.lines = 8, super.key});

  final String text;
  final int lines;

  @override
  State<LongNote> createState() => _LongNoteState();
}

class _LongNoteState extends State<LongNote> {
  bool _whole = false;

  @override
  Widget build(BuildContext context) {
    final style = Type.body.ink(context);
    return LayoutBuilder(
      builder: (context, box) {
        final words = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: widget.lines + 1,
        )..layout(maxWidth: box.maxWidth);
        // Nobody should have to tap to be shown a single extra line.
        final fits = !words.didExceedMaxLines;
        words.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Grow(
              duration: Motion.settle,
              alignment: Alignment.topLeft,
              child: Text(
                widget.text,
                style: style,
                maxLines: fits || _whole ? null : widget.lines,
                overflow: fits || _whole ? null : TextOverflow.ellipsis,
              ),
            ),
            if (!fits)
              Pressable(
                onTap: () => setState(() => _whole = !_whole),
                label: _whole ? 'Show less' : 'Read all of it',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46, minWidth: 80),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      _whole ? 'Show less' : 'Read all of it',
                      style: Type.smallStrong.tint(context.palette.sunInk),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Something the state or the trail asks of everyone.
class RuleRow extends StatelessWidget {
  const RuleRow(this.rule, {super.key});

  final StateRule rule;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rule.title, style: Type.bodyStrong.ink(context)),
        const SizedBox(height: 3),
        Text(rule.text, style: Type.small.soft(context)),
        if (rule.url case final url?)
          TextLink(
            icon: Icons.open_in_new_rounded,
            label: 'Open ${Uri.parse(url).host}',
            onTap: () => Outside.web(context, url),
          ),
      ],
    ),
  );
}

/// A page the facts came from.
class SourceRow extends StatelessWidget {
  const SourceRow(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.parse(url);
    final page = [
      for (final part in uri.pathSegments)
        if (part.contains('-') && !part.contains('.')) part,
    ].lastOrNull;
    return TrailRow(
      title: uri.host.replaceFirst('www.', ''),
      detail: page?.replaceAll('-', ' '),
      trailing: Icon(Icons.open_in_new_rounded, size: 18, color: context.palette.inkFaint),
      onTap: () => Outside.web(context, url),
    );
  }
}

/// How a trek stands today, as far as anyone could find out, and when that was.
class AccessLine extends StatelessWidget {
  AccessLine.of(Trek trek, {super.key})
    : label = trek.access.label,
      tone = switch (trek.access) {
        Access.closed => Tone.danger,
        Access.restricted => Tone.warn,
        Access.permitOnly || Access.seasonal => Tone.plain,
        Access.open => Tone.good,
      },
      // "2027-01-01" as people write it, or null when nobody noted it down.
      checked = switch (DateTime.tryParse(trek.checkedOn)) {
        final day? => Format.date(day),
        null => null,
      };

  final String label;
  final Tone tone;
  final String? checked;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Tag(label, tone: tone),
      if (checked case final checked?) Text('Checked on $checked', style: Type.small.soft(context)),
    ],
  );
}
