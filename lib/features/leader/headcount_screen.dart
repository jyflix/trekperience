import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class HeadcountScreen extends StatelessWidget {
  const HeadcountScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Headcount', children: []);
}
