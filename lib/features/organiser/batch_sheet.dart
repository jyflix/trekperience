import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';
import 'batch_detail.dart';

/// Opens everything there is to know and do about one batch.
Future<void> showBatch(BuildContext context, String batchId) => showTrailSheet<void>(
  context,
  builder: (sheet) => BatchDetail(
    batchId,
    // Whatever comes next belongs to the page underneath: the sheet makes way
    // first, so that coming back does not land on it.
    leave: (next) {
      Navigator.of(sheet).pop();
      if (context.mounted) next(context);
    },
  ),
);
