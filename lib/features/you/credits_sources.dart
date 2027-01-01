import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/catalog/treks_data.dart';
import '../../domain/domain.dart';

/// The pages behind every trek, so that nobody has to take our word for it.
Future<void> showSources(BuildContext context) => showTrailSheet<void>(
  context,
  title: 'Where it was read',
  tall: true,
  builder: (_) => const _Sources(),
);

class _Sources extends StatefulWidget {
  const _Sources();

  @override
  State<_Sources> createState() => _SourcesState();
}

class _SourcesState extends State<_Sources> {
  String? _open;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, trek) in catalogTreks.indexed) ...[
        if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.line),
        TrailRow(
          title: trek.name,
          detail:
              '${Format.plural(trek.sources.length, 'page')}, '
              'read on ${Format.date(DateTime.parse(trek.checkedOn))}',
          trailing: AnimatedRotation(
            turns: trek.id == _open ? .5 : 0,
            duration: Motion.reduced(context) ? Duration.zero : Motion.base,
            child: Icon(Icons.expand_more_rounded, color: context.palette.inkFaint),
          ),
          onTap: () => setState(() => _open = trek.id == _open ? null : trek.id),
        ),
        AnimatedSize(
          duration: Motion.reduced(context) ? Duration.zero : Motion.base,
          curve: Motion.ascend,
          alignment: Alignment.topCenter,
          child: trek.id == _open ? _Pages(trek) : const SizedBox(width: double.infinity),
        ),
      ],
    ],
  );
}

class _Pages extends StatelessWidget {
  const _Pages(this.trek);

  final Trek trek;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final url in trek.sources)
          Pressable(
            onTap: () => Outside.web(context, url),
            depth: .015,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Icon(Icons.open_in_new_rounded, size: 18, color: context.palette.sunInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        plainAddress(url),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.small.ink(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// An address without what nobody reads: "indiahikes.com/goechala".
String plainAddress(String url) =>
    url.replaceFirst(RegExp('^https?://(www[.])?'), '').replaceFirst(RegExp(r'/$'), '');
