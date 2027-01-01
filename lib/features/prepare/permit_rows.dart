import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/access_look.dart';
import '../../common/heights.dart';
import '../../common/outside.dart';
import '../../common/source_link.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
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
                            child: SnugText(ask.name, lines: null),
                          ),
                          const SizedBox(height: 5),
                          SnugText(
                            inLines(ask.permit.where),
                            lines: null,
                            style: Type.smallStrong.ink(context),
                          ),
                          if (ask.permit.note.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            HeightText(ask.permit.note, style: Type.small.soft(context)),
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
          Flexible(
            child: SnugText(
              inLines(label),
              lines: null,
              style: Type.smallStrong.tint(context.palette.sunInk),
            ),
          ),
        ],
      ),
    ),
  );
}

/// An access note. One too long for the page shows what decides, whole, and the
/// rest after a tap.
class LongNote extends ConsumerStatefulWidget {
  const LongNote(this.text, {this.lines = 8, super.key});

  final String text;
  final int lines;

  @override
  ConsumerState<LongNote> createState() => _LongNoteState();
}

class _LongNoteState extends ConsumerState<LongNote> {
  bool _whole = false;

  @override
  Widget build(BuildContext context) {
    final style = Type.body.ink(context);
    final text = ref.heightsIn(widget.text);
    final (:lead, :rest) = splitNote(widget.text);
    return LayoutBuilder(
      builder: (context, box) {
        final words = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: widget.lines + 1,
        )..layout(maxWidth: box.maxWidth);
        // Nobody should have to tap to be shown a single extra line.
        final fits = rest.isEmpty || !words.didExceedMaxLines;
        words.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Grow(
              duration: Motion.settle,
              alignment: Alignment.topLeft,
              child: Text(fits || _whole ? text : ref.heightsIn(lead), style: style),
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
    final uri = sourceLink(url);
    // An organiser may have written down a person or a day.
    if (uri == null) return TrailRow(title: url);
    return TrailRow(
      title: sourceName(url),
      detail: _pageOf(uri),
      trailing: Icon(Icons.open_in_new_rounded, size: 18, color: context.palette.inkFaint),
      onTap: () => Outside.web(context, '$uri'),
    );
  }

  /// "Triund trek", from an address that ends in `/triund-trek`. Null when it
  /// has numbers in it: those are the site's own, and mean nothing to a reader.
  static String? _pageOf(Uri uri) {
    final page = uri.pathSegments.where((part) => part.contains('-')).lastOrNull;
    if (page == null || page.contains(RegExp('[0-9._%]'))) return null;
    // Some sites write a hard hyphen, which the letters of the app do not have.
    final words = page.split(RegExp('[-\u2010\u2011]')).where((word) => word.isNotEmpty).join(' ');
    return words.isEmpty ? null : '${words[0].toUpperCase()}${words.substring(1)}';
  }
}

/// How a trek stands today, as far as anyone could find out, and when that was.
class AccessLine extends StatelessWidget {
  AccessLine.of(this.trek, {super.key})
    : // "2027-01-01" as people write it, or null when nobody noted it down.
      checked = switch (DateTime.tryParse(trek.checkedOn)) {
        final day? => Format.date(day),
        null => null,
      };

  final Trek trek;
  final String? checked;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      AccessSign(trek),
      if (checked case final checked?) Text('Checked on $checked', style: Type.small.soft(context)),
    ],
  );
}
