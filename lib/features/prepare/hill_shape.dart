import 'dart:ui';

import '../../core/scenery/noise.dart' show clamp01, lerp;
import '../../data/climb_plan.dart';

/// The hillside that training climbs, in its own units: a level terrace for
/// every week, and a step up from it for every session. Up is negative.
abstract final class HillShape {
  static const start = 74.0;
  static const terrace = 58.0;
  static const tread = 17.0;
  static const riser = 12.5;

  /// The level ground at the top, past the last step.
  static const top = 190.0;

  /// Where a week's terrace begins, by its number.
  static double terraceX(int number) =>
      start + (number - 1) * terrace + ClimbPlan.weeks[number - 1].stepsBelow * tread;

  static double terraceY(int number) => -ClimbPlan.weeks[number - 1].stepsBelow * riser;

  /// Where the stone with the week's number stands.
  static Offset stone(int number) => Offset(terraceX(number) + 17, terraceY(number));

  static double get summitX => start + ClimbPlan.weeks.length * terrace + ClimbPlan.steps * tread;
  static double get summitY => -ClimbPlan.steps * riser;
  static double get width => summitX + top;

  /// Where somebody stands who has done [steps] sessions. Between two whole
  /// numbers they are in the air, on their way to the next step.
  static Offset at(double steps) {
    final whole = steps.floor();
    final a = _rest(whole), b = _rest(whole + 1);
    final t = steps - whole;
    return Offset(lerp(a.dx, b.dx, t), lerp(a.dy, b.dy, t));
  }

  /// A whole number of sessions: on that step, or on the terrace it leads to.
  static Offset _rest(int steps) {
    if (steps >= ClimbPlan.steps) return Offset(summitX + 34, summitY);
    final week = ClimbPlan.weeks.lastWhere((week) => week.stepsBelow <= steps);
    final into = steps - week.stepsBelow;
    final end = terraceX(week.number) + terrace;
    return into == 0
        ? Offset(end - 14, terraceY(week.number))
        : Offset(end + (into - .5) * tread, terraceY(week.number) - into * riser);
  }

  /// The height of the ground under [x], smoothed. The eye follows this rather
  /// than every single step.
  static double groundY(double x) {
    if (x <= start) return 0;
    if (x >= summitX) return summitY;
    for (final week in ClimbPlan.weeks.reversed) {
      final from = terraceX(week.number);
      if (x < from) continue;
      final y = terraceY(week.number);
      final into = clamp01(
        (x - from - terrace * .5) / (terrace * .5 + week.sessions.length * tread),
      );
      return y - into * week.sessions.length * riser;
    }
    return 0;
  }

  /// The week whose terrace or steps are at [x].
  static int weekAt(double x) => ClimbPlan.weeks
      .lastWhere((week) => terraceX(week.number) <= x, orElse: () => ClimbPlan.weeks.first)
      .number;

  /// The edge of the ground, from far left to far right.
  static final Path edge = () {
    final path = Path()..moveTo(-400, 0);
    path.lineTo(start, 0);
    for (final week in ClimbPlan.weeks) {
      var x = terraceX(week.number) + terrace, y = terraceY(week.number);
      path.lineTo(x, y);
      for (var i = 0; i < week.sessions.length; i++) {
        y -= riser;
        path.lineTo(x, y);
        x += tread;
        path.lineTo(x, y);
      }
    }
    return path..lineTo(width + 400, summitY);
  }();
}
