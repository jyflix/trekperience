import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class HealthRoundScreen extends StatelessWidget {
  const HealthRoundScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Health round', children: []);
}
