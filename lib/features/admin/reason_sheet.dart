import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import 'person_concerns.dart';

/// Asks for the reason behind a no. Returns it, or null when the admin thought
/// better of it.
///
/// Somebody is going to read it, so there is no way past an empty field.
/// [ideas] are openings to choose from and finish, [concerns] what else would
/// come of it.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String explain,
  required List<String> ideas,
  required String action,
  List<String> concerns = const [],
  bool danger = true,
}) => showTrailSheet<String>(
  context,
  title: title,
  builder: (_) => _ReasonForm(
    explain: explain,
    concerns: concerns,
    ideas: ideas,
    action: action,
    danger: danger,
  ),
);

class _ReasonForm extends StatefulWidget {
  const _ReasonForm({
    required this.explain,
    required this.concerns,
    required this.ideas,
    required this.action,
    required this.danger,
  });

  final String explain;
  final List<String> concerns;
  final List<String> ideas;
  final String action;
  final bool danger;

  @override
  State<_ReasonForm> createState() => _ReasonFormState();
}

class _ReasonFormState extends State<_ReasonForm> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _use(String idea) => _text.value = TextEditingValue(
    text: idea,
    selection: TextSelection.collapsed(offset: idea.length),
  );

  @override
  Widget build(BuildContext context) {
    final reason = _text.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.explain, style: Type.body.soft(context)),
        if (widget.concerns.isNotEmpty) const SizedBox(height: 10),
        for (final concern in widget.concerns) SignedLine.warning(concern, context.palette),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final idea in widget.ideas)
              PickChip(label: idea, picked: reason == idea, onTap: () => _use(idea)),
          ],
        ),
        const SizedBox(height: 18),
        Entry(label: 'Reason', controller: _text, lines: 2, hint: 'In your own words'),
        const SizedBox(height: 18),
        SunButton(
          label: widget.action,
          danger: widget.danger,
          onPressed: reason.isEmpty ? null : () => Navigator.pop(context, reason),
        ),
      ],
    );
  }
}
