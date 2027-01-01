import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'data/store/json_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final store = await PrefsJsonStore.open();
  runApp(
    ProviderScope(
      overrides: [jsonStoreProvider.overrideWithValue(store)],
      child: const TrekperienceApp(),
    ),
  );
}
