import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'data/store/json_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Phones stay upright, as iOS phones already do by Info.plist: a trek is
  // followed with one hand. Tablets may turn.
  final display = WidgetsBinding.instance.platformDispatcher.views.first.display;
  if (display.size.shortestSide / display.devicePixelRatio < 600) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  final store = await PrefsJsonStore.open();
  runApp(
    ProviderScope(
      overrides: [jsonStoreProvider.overrideWithValue(store)],
      child: const TrekperienceApp(),
    ),
  );
}
