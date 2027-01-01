import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class IncidentScreen extends StatelessWidget {
  const IncidentScreen({required this.incidentId, super.key});

  final String incidentId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Incident', children: []);
}
