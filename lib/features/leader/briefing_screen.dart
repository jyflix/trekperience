import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class BriefingScreen extends StatelessWidget {
  const BriefingScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Briefing', children: []);
}
