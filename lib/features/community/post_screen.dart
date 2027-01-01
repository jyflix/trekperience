import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class PostScreen extends StatelessWidget {
  const PostScreen({required this.postId, super.key});

  final String postId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Post', children: []);
}
