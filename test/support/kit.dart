import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/motion.dart';
import 'package:trekperience/core/theme/theme.dart';

import 'shot.dart';

export 'shot.dart';

/// Shows one part of the kit by itself, without a store behind it.
Future<void> pumpPart(
  WidgetTester tester,
  Widget part, {
  Size size = const Size(320, 640),
  double textScale = 1,
  bool still = false,
  bool dark = false,
}) async {
  usePhone(tester, size: size);
  muteSensors();
  Haptics.enabled = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? TrailTheme.dark : TrailTheme.day,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: still),
        child: child!,
      ),
      home: Scaffold(body: SafeArea(child: part)),
    ),
  );
}
