import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class CompareScreen extends StatelessWidget {
  const CompareScreen({this.a, this.b, super.key});

  final String? a;
  final String? b;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Compare', children: []);
}
