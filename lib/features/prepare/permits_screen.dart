import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class PermitsScreen extends StatelessWidget {
  const PermitsScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Permits', children: []);
}
