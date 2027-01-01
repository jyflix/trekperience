import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/heights.dart';
import '../../common/outside.dart';
import '../../common/source_link.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../domain/models/trek.dart';
import 'access_panel.dart';

/// The road there, the papers and the bag.
class BeforeYouGo extends StatelessWidget {
  const BeforeYouGo({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) {
    final permits = trek.permits.length;
    return Padding(
      padding: Space.pageOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Getting there', padding: EdgeInsets.only(top: 38, bottom: 8)),
          if (trek.gettingThere.isNotEmpty)
            HeightText(trek.gettingThere, style: Type.body.ink(context)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextAction(
              label: 'Open ${trek.base.name} in maps',
              icon: Icons.north_east_rounded,
              onTap: () => Outside.map(context, trek.base.lat, trek.base.lng, trek.base.name),
            ),
          ),
          const SizedBox(height: 8),
          RowGroup(
            children: [
              if (permits > 0)
                TrailRow(
                  icon: Icons.description_outlined,
                  title: Format.plural(permits, 'permit'),
                  detail: trek.permits.map((permit) => permit.name).join(', '),
                  onTap: () => context.push(Routes.permits(trek.id)),
                ),
              TrailRow(
                icon: Icons.backpack_outlined,
                title: 'Packing list',
                detail: 'Made for this trek and this time of year',
                onTap: () => context.push(Routes.packing(trek.id)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The plants and animals of the trail.
class LookOutFor extends StatelessWidget {
  const LookOutFor({required this.trek, super.key});

  final Trek trek;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.pageOf(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Look out for', padding: EdgeInsets.only(top: 38, bottom: 10)),
        for (final (label, names) in [
          ('Trees and flowers', trek.flora),
          ('Birds and animals', trek.fauna),
        ])
          if (names.isNotEmpty) ...[
            Text(label, style: Type.small.soft(context)),
            const SizedBox(height: 2),
            Text(names.join(', '), style: Type.bodyStrong.ink(context)),
            const SizedBox(height: 14),
          ],
      ],
    ),
  );
}

/// Where the facts come from, and how old they are. Stands with the facts and
/// not at the foot of the page, where it would vouch for reviews too.
class Sources extends StatefulWidget {
  const Sources({required this.trek, super.key});

  final Trek trek;

  @override
  State<Sources> createState() => _SourcesState();
}

class _SourcesState extends State<Sources> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final trek = widget.trek;
    final on = DateTime.tryParse(trek.checkedOn);
    final c = context.palette;
    return Padding(
      padding: Space.pageOf(context).copyWith(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (on != null) 'Checked on ${Format.date(on)}.',
              if (trek.sources.isNotEmpty)
                'The route, heights, permits and way there come from '
                    '${Format.plural(trek.sources.length, 'source')}.'
              else
                'Written by its organiser.',
            ].join(' '),
            style: Type.small.soft(context),
          ),
          if (trek.sources.isNotEmpty)
            TextAction(
              label: _open ? 'Hide the sources' : 'Show the sources',
              onTap: () => setState(() => _open = !_open),
            ),
          if (_open)
            for (final source in trek.sources)
              if (sourceLink(source) case final page?)
                TrailRow(
                  title: sourceName(source),
                  trailing: Icon(Icons.north_east_rounded, size: 18, color: c.inkFaint),
                  onTap: () => Outside.web(context, '$page'),
                )
              else
                TrailRow(title: source),
        ],
      ),
    );
  }
}
