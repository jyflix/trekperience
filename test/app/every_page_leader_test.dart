import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

import '../support/every_page.dart';
import '../support/whole_app.dart';

/// Every page for somebody who leads them.
void main() {
  setUpAll(loadFonts);

  testEveryPage(Role.leader);
}
