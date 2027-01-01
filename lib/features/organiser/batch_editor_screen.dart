import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class BatchEditorScreen extends StatelessWidget {
  const BatchEditorScreen({this.batchId, super.key});

  final String? batchId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Batch editor', children: []);
}
