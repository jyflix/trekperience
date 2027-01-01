import 'package:material_ui/material_ui.dart';

/// Whether someone reads with letters so large that what usually stands side
/// by side has to go below each other.
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;
