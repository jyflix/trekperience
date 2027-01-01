import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class TrekDetailScreen extends StatelessWidget {
  const TrekDetailScreen({required this.trekId, super.key});

  final String trekId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Trek detail', children: []);
}
