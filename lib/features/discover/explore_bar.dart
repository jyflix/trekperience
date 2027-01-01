import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/util/format.dart';
import '../../data/store/treks.dart';
import 'trek_filter.dart';

/// Search and the filters people reach for most. Stays put above both the
/// stones and the map.
class ExploreBar extends StatelessWidget {
  const ExploreBar({
    required this.controller,
    required this.query,
    required this.thisMonth,
    required this.onQuery,
    required this.onFilters,
    super.key,
  });

  final TextEditingController controller;
  final TrekQuery query;
  final int thisMonth;
  final ValueChanged<TrekQuery> onQuery;

  /// Opens the rest of the filters.
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final month = query.month ?? thisMonth;
    final weekend = query.stays.isNotEmpty && query.stays.every(TrekQuery.aWeekend.contains);
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.gutter, 10, Space.gutter, 0),
            child: Row(
              children: [
                // Roles without this tab have it open as a page.
                if (Navigator.of(context).canPop()) ...[
                  RoundAction(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(child: _search(context)),
                const SizedBox(width: 10),
                const _SavedAction(),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(Space.gutter, 10, Space.gutter, 10),
            child: Row(
              children: [
                PickChip(
                  label: query.count == 0 ? 'Filters' : 'Filters, ${query.count} on',
                  icon: Icons.tune_rounded,
                  picked: false,
                  onTap: onFilters,
                ),
                const SizedBox(width: 8),
                PickChip(
                  label: Format.month(month),
                  picked: query.month != null,
                  onTap: () => onQuery(
                    query.month == null
                        ? query.copyWith(month: month)
                        : query.without(TrekFilter.month),
                  ),
                ),
                const SizedBox(width: 8),
                PickChip(
                  label: 'A weekend',
                  picked: weekend,
                  onTap: () => onQuery(
                    weekend
                        ? query.without(TrekFilter.stays)
                        : query.copyWith(stays: TrekQuery.aWeekend),
                  ),
                ),
                const SizedBox(width: 8),
                PickChip(
                  label: 'First trek, with a guide',
                  picked: query.firstTrek,
                  onTap: () => onQuery(query.copyWith(firstTrek: !query.firstTrek)),
                ),
                const SizedBox(width: 8),
                PickChip(
                  label: 'Dates available',
                  picked: query.withDates,
                  onTap: () => onQuery(query.copyWith(withDates: !query.withDates)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _search(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, typed, _) => TextField(
      controller: controller,
      onChanged: (text) => onQuery(query.copyWith(text: text)),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      style: Type.body.ink(context),
      decoration: InputDecoration(
        hintText: 'Name, state, lake, fort',
        hintMaxLines: 1,
        prefixIcon: const Icon(Icons.search_rounded),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        suffixIcon: typed.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear the search',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () {
                  controller.clear();
                  onQuery(query.without(TrekFilter.text));
                },
              ),
      ),
    ),
  );
}

class _SavedAction extends ConsumerWidget {
  const _SavedAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedTreksProvider.select((ids) => ids.length));
    return RoundAction(
      icon: saved == 0 ? Icons.favorite_border_rounded : Icons.favorite_rounded,
      label: saved == 0 ? 'Saved treks' : 'Saved treks, $saved',
      size: 50,
      onPressed: () => context.push(Routes.saved),
    );
  }
}
