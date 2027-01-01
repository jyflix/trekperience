import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class RecapScreen extends StatelessWidget {
  const RecapScreen({required this.logId, super.key});

  final String logId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Recap', children: []);
}
