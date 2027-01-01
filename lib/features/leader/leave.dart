import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';

/// Closes a tool. Opened by a link there is no page beneath it, and then the
/// Field tab is where it belongs.
void leaveTool(BuildContext context) => context.canPop() ? context.pop() : context.go(Routes.field);
