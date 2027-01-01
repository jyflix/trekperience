import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/data/store/treks.dart';

import '../support/app.dart';

/// Every trek's card, to look for names that do not fit and scenes that do not
/// suit their mountain.
void main() {
  setUpAll(loadFonts);

  testWidgets('every trek as a stone', (tester) async {
    await pumpScreen(tester, const _Wall(), size: const Size(1290, 1500));
    await shoot(tester, 'catalog');
  });
}

class _Wall extends ConsumerWidget {
  const _Wall();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          for (final trek in ref.watch(liveTreksProvider))
            TrekStone(trek: trek, width: 196, height: 272),
        ],
      ),
    ),
  );
}
