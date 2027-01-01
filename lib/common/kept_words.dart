import 'package:material_ui/material_ui.dart';

import '../data/store/unsent.dart';

/// The words in a field, which outlive the page it is on: whoever goes to look
/// something up finds them again. Clear the field once they are sent.
class KeptWords extends TextEditingController {
  /// [place] is where they wait, such as `post/p-7`.
  KeptWords(this._unsent, this.place) : super(text: _unsent.at(place)) {
    addListener(_keep);
  }

  final Unsent _unsent;
  final String place;

  void _keep() => _unsent.keep(place, text);
}
