import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/every_page.dart';
import '../support/whole_app.dart';

/// Every page for the one who keeps it all in order.
void main() {
  setUpAll(loadFonts);

  testEveryPage(Role.admin);
}
