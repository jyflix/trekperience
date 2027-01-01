import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class PassScreen extends StatelessWidget {
  const PassScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Pass', children: []);
}
