import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class PackingScreen extends StatelessWidget {
  const PackingScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Packing', children: []);
}
