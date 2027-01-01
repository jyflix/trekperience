import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class JournalEntryScreen extends StatelessWidget {
  const JournalEntryScreen({required this.logId, super.key});

  final String logId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Journal entry', children: []);
}
