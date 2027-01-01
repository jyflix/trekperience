import '../../domain/domain.dart';

/// Plans to travel together whose day has not passed, soonest first. On the
/// same day, the ones with a free seat come before the full ones.
List<Post> upcomingPlans(Iterable<Post> posts, DateTime now) =>
    [
      for (final post in posts)
        if (post.buddy case final plan? when now.daysUntil(plan.date) >= 0) post,
    ]..sort((a, b) {
      final byDay = a.buddy!.date.dateOnly.compareTo(b.buddy!.date.dateOnly);
      if (byDay != 0) return byDay;
      final byRoom = (a.buddy!.seatsLeft > 0 ? 0 : 1) - (b.buddy!.seatsLeft > 0 ? 0 : 1);
      return byRoom != 0 ? byRoom : b.at.compareTo(a.at);
    });
