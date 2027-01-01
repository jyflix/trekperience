import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/clock.dart';
import '../../data/store/posts.dart';
import '../../data/store/users.dart';
import 'plans.dart';

/// Asks where someone is leaving from. Returns null when the sheet is
/// dismissed.
Future<String?> askForCity(BuildContext context, String now) =>
    showTrailSheet<String>(context, title: 'Leaving from', builder: (_) => _CityForm(now));

class _CityForm extends ConsumerStatefulWidget {
  const _CityForm(this.now);

  final String now;

  @override
  ConsumerState<_CityForm> createState() => _CityFormState();
}

class _CityFormState extends ConsumerState<_CityForm> {
  // Empty when the city is one of the chips already.
  late final _city = TextEditingController(text: _cities().contains(widget.now) ? '' : widget.now);

  /// The same spelling as everyone else, so that people find each other.
  Set<String> _cities() => {
    ?ref.read(currentUserProvider)?.city,
    for (final post in upcomingPlans(ref.read(feedProvider), ref.read(clockProvider)()))
      post.buddy!.fromCity,
  }..removeWhere((city) => city.isEmpty);

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  void _pick(String city) => Navigator.of(context).pop(city.trim());

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final city in _cities())
              PickChip(label: city, picked: city == widget.now, onTap: () => _pick(city)),
          ],
        ),
        const SizedBox(height: 18),
        Entry(
          label: 'Another city',
          controller: _city,
          action: TextInputAction.done,
          autofill: const [AutofillHints.addressCity],
          formatters: [LengthLimitingTextInputFormatter(40)],
          onChanged: (_) => setState(() {}),
          onSubmitted: (city) {
            if (city.trim().isNotEmpty) _pick(city);
          },
        ),
        const SizedBox(height: 18),
        SunButton(
          label: 'Leave from here',
          onPressed: _city.text.trim().isEmpty ? null : () => _pick(_city.text),
        ),
      ],
    );
  }
}
