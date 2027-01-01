import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class SplitScreen extends StatelessWidget {
  const SplitScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Split', children: []);
}
