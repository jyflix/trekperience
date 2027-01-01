import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../core/theme/palette.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/search_field.dart';
import '../../core/util/format.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'flag_band.dart';
import 'flag_words.dart';
import 'people_crowd.dart';
import 'people_filter.dart';

/// Finds one person among everyone.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _text = TextEditingController();
  late final _typing = FocusNode()..addListener(() => setState(() {}));
  PeopleFilter _filter = PeopleFilter.everyone;

  @override
  void dispose() {
    _text.dispose();
    _typing.dispose();
    super.dispose();
  }

  void _look(PeopleFilter filter) => setState(() => _filter = filter);

  void _everyone() {
    _text.clear();
    _look(PeopleFilter.everyone);
  }

  Future<void> _pickCity(List<AppUser> people) async {
    final cities = citiesOf(people);
    final city = await showTrailSheet<String>(
      context,
      title: 'Where they live',
      builder: (context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: city, value: count) in cities.entries)
            PickChip(
              label: count == 1 ? city : '$city, $count',
              picked: city == _filter.city,
              onTap: () => Navigator.pop(context, city),
            ),
        ],
      ),
    );
    if (city != null && mounted) _look(_filter.withCity(city == _filter.city ? null : city));
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(usersProvider);
    final found = _filter.find(people);
    final suspended = people.where((user) => user.suspended).length;
    // Beside a tag in large letters there is no room left for a name.
    final roomy = MediaQuery.textScalerOf(context).scale(1) < 1.3;
    final everyone = Format.plural(people.length, 'person', 'people');
    return TabPage(
      title: _filter.isEmpty ? everyone : '${found.isEmpty ? 'None' : found.length} of $everyone',
      children: [
        const FlagBands(only: [PlatformFlag.signUps]),
        SearchField(
          controller: _text,
          focusNode: _typing,
          hint: 'Name, city, company or phone',
          shortHint: 'Name or phone',
          onChanged: (text) => _look(_filter.withText(text)),
        ),
        const SizedBox(height: 16),
        PeopleCrowd(
          people: people,
          filter: _filter,
          gathered: _typing.hasFocus || _filter.text.isNotEmpty,
          onRole: (role) => _look(_filter.withRole(role)),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PickChip(
              label: _filter.city ?? 'Any city',
              icon: Icons.place_outlined,
              picked: _filter.city != null,
              onTap: () => _filter.city == null ? _pickCity(people) : _look(_filter.withCity(null)),
            ),
            PickChip(
              label: suspended == 0 ? 'None suspended' : 'Suspended, $suspended',
              icon: Icons.pause_circle_outline_rounded,
              picked: _filter.suspended,
              onTap: suspended == 0 && !_filter.suspended
                  ? null
                  : () => _look(_filter.withSuspended(!_filter.suspended)),
            ),
            if (!_filter.isEmpty)
              PickChip(
                label: 'Show everyone',
                icon: Icons.close_rounded,
                picked: false,
                onTap: _everyone,
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (found.isEmpty)
          EmptyState(
            title: 'Nobody like that',
            message: 'No name, city, company or phone number here matches.',
            action: 'Show everyone',
            onAction: _everyone,
          )
        else
          for (final (i, user) in found.indexed)
            DecoratedBox(
              key: ValueKey(user.id),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: context.palette.line)),
              ),
              child: PersonRow(
                user: user,
                detail: [
                  if (user.suspended && !roomy) 'Suspended',
                  user.role.label,
                  if (user.city.isNotEmpty) user.city,
                  ?user.company,
                ].join(', '),
                trailing: user.suspended && roomy
                    ? const Tag('Suspended', tone: Tone.warn, icon: Icons.pause_rounded)
                    : null,
                onTap: () => context.push(Routes.person(user.id)),
              ),
            ),
      ],
    );
  }
}
