import 'package:material_ui/material_ui.dart';

import '../core/ui/layout.dart';

/// One thing to do in a [showChoices] sheet.
class SheetChoice {
  const SheetChoice({
    required this.icon,
    required this.title,
    required this.then,
    this.detail,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final bool danger;

  /// Runs once the sheet is on its way out, so that it can open another.
  final VoidCallback then;
}

/// The menu of a single thing, such as a message or a post: a few rows that
/// stand under their heading.
Future<void> showChoices(
  BuildContext context, {
  required String title,
  required List<SheetChoice> choices,
}) async {
  final picked = await showTrailSheet<SheetChoice>(
    context,
    title: title,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final choice in choices)
          TrailRow(
            icon: choice.icon,
            title: choice.title,
            detail: choice.detail,
            danger: choice.danger,
            onTap: () => Navigator.of(sheet).pop(choice),
          ),
      ],
    ),
  );
  if (context.mounted) picked?.then();
}
