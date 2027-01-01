import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'word_pill.dart';

/// From one place to another; null means anywhere.
@immutable
class Way {
  const Way({this.from, this.trekId});

  final String? from;
  final String? trekId;

  bool leadsTo(Post post) =>
      (from == null || post.buddy?.fromCity == from) && (trekId == null || post.trekId == trekId);

  /// The composer, with what is known filled in.
  String get compose => Uri(
    path: Routes.compose,
    queryParameters: {'kind': PostKind.buddy.name, 'from': ?from, 'trek': ?trekId},
  ).toString();

  @override
  bool operator ==(Object other) => other is Way && other.from == from && other.trekId == trekId;

  @override
  int get hashCode => Object.hash(from, trekId);
}

/// A sentence with two words in it that can be changed: from anywhere to any
/// trek.
class WayFilter extends ConsumerWidget {
  const WayFilter({required this.way, required this.plans, required this.onChanged, super.key});

  final Way way;

  /// Every plan there is. Only places that someone goes to are offered.
  final List<Post> plans;
  final ValueChanged<Way> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final treks = {for (final trek in ref.watch(liveTreksProvider)) trek.id: trek.name};
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 9,
        runSpacing: 9,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('From', style: Type.heading.ink(context)),
          WordPill(
            way.from ?? 'anywhere',
            label: 'From ${way.from ?? 'anywhere'}',
            picked: way.from != null,
            onTap: () async {
              final picked = await _ask(
                context,
                title: 'Leaving from',
                any: 'Anywhere',
                picked: way.from,
                options: {
                  for (final city in _count((plan) => plan.buddy!.fromCity).keys) city: city,
                },
                counts: _count((plan) => plan.buddy!.fromCity),
              );
              if (picked != null) onChanged(Way(from: picked.$1, trekId: way.trekId));
            },
          ),
          Text('to', style: Type.heading.ink(context)),
          WordPill(
            treks[way.trekId] ?? 'any trek',
            label: 'To ${treks[way.trekId] ?? 'any trek'}',
            picked: way.trekId != null,
            onTap: () async {
              final counts = _count((plan) => plan.trekId);
              final picked = await _ask(
                context,
                title: 'Going to',
                any: 'Any trek',
                picked: way.trekId,
                options: {for (final id in counts.keys) id: treks[id] ?? 'Another trek'},
                counts: counts,
              );
              if (picked != null) onChanged(Way(from: way.from, trekId: picked.$1));
            },
          ),
        ],
      ),
    );
  }

  /// How many plans there are for each answer to [of].
  Map<String, int> _count(String? Function(Post plan) of) {
    final counts = <String, int>{};
    for (final plan in plans) {
      if (of(plan) case final key?) counts.update(key, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  /// The pick, wrapped so that "any" can be told from a dismissed sheet.
  static Future<(String?,)?> _ask(
    BuildContext context, {
    required String title,
    required String any,
    required String? picked,
    required Map<String, String> options,
    required Map<String, int> counts,
  }) => showTrailSheet<(String?,)>(
    context,
    title: title,
    builder: (sheet) => Column(
      children: [
        for (final (id, name) in [(null, any), for (final e in options.entries) (e.key, e.value)])
          TrailRow(
            title: name,
            detail: id == null ? null : Format.plural(counts[id]!, 'plan'),
            trailing: id == picked
                ? Icon(Icons.check_rounded, color: sheet.palette.ink, semanticLabel: 'Picked')
                : const SizedBox.shrink(),
            onTap: () => Navigator.of(sheet).pop((id,)),
          ),
      ],
    ),
  );
}
