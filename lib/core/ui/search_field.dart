import 'package:material_ui/material_ui.dart';

import '../theme/type.dart';

/// Finds something in a list as you type: a lens in front, and a cross at the
/// end as soon as there is something to clear.
class SearchField extends StatelessWidget {
  const SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.shortHint,
    this.focusNode,
    this.fill,
    super.key,
  });

  final TextEditingController controller;

  /// What the search understands, such as "Name, town, lake, fort".
  final String hint;

  /// Takes the place of [hint] where letters are large and it would be cut off.
  final String? shortHint;

  /// Also called, with nothing, when the field is cleared.
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;

  /// For a field that lies on the colour of fields, as in a sheet.
  final Color? fill;

  static const _lens = 48.0, _cross = 48.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final said = shortHint == null || _fits(context, hint, box.maxWidth - _lens - 12)
          ? hint
          : shortHint!;
      return ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, typed, _) => Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              style: Type.body.ink(context),
              decoration: InputDecoration(
                hintText: said,
                hintMaxLines: 1,
                fillColor: fill,
                prefixIcon: const Icon(Icons.search_rounded),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                suffixIcon: typed.text.isEmpty ? null : const SizedBox(width: _cross),
              ),
            ),
            // Laid over the field and not put into it: a button in there is lost
            // to screen readers while the field stands at the edge of a list.
            if (typed.text.isNotEmpty)
              IconButton(
                tooltip: 'Clear the search',
                constraints: const BoxConstraints.tightFor(width: _cross, height: _cross),
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
          ],
        ),
      );
    },
  );

  static bool _fits(BuildContext context, String hint, double room) {
    final painter = TextPainter(
      text: TextSpan(text: hint, style: Type.body.asThePhoneHasIt(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= room;
    painter.dispose();
    return fits;
  }
}
