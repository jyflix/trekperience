import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class BatchRoomScreen extends StatelessWidget {
  const BatchRoomScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Batch room', children: []);
}
