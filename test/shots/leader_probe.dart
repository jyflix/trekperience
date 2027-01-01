import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/store/batches.dart';
import 'package:trekperience/features/leader/batch_gaps.dart';

import '../support/app.dart';

// ignore_for_file: avoid_print
void main() {
  testWidgets('probe', (tester) async {
    for (final who in ['u-stanzin', 'u-sayali', 'u-arjun', 'u-pema']) {
      final c = await pumpScreen(tester, const SizedBox(), as: who);
      for (final b in c.read(myBatchesProvider)) {
        print('$who ${b.id} ${b.status.name}: ${c.read(batchGapsProvider(b.id))}');
      }
    }
  });
}
