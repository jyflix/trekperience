import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class BookingFlowScreen extends StatelessWidget {
  const BookingFlowScreen({required this.trekId, this.batchId, super.key});

  final String trekId;
  final String? batchId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Booking flow', children: []);
}
