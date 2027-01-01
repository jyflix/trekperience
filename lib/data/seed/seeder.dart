import '../../domain/domain.dart';
import '../catalog/treks_data.dart';
import 'batches.dart';
import 'bookings.dart';
import 'desk.dart';
import 'drafts.dart';
import 'health.dart';
import 'homework.dart';
import 'incidents.dart';
import 'logs.dart';
import 'moments.dart';
import 'notices.dart';
import 'people.dart';
import 'posts.dart';
import 'reviews.dart';
import 'rooms.dart';
import 'trail_reports.dart';

/// Everything that has happened in the demo so far.
///
/// Lists are newest first, apart from [messages], which reads like a chat.
class SeedWorld {
  const SeedWorld({
    required this.users,
    required this.treks,
    required this.batches,
    required this.bookings,
    required this.posts,
    required this.trailReports,
    required this.reviews,
    required this.messages,
    required this.incidents,
    required this.approvals,
    required this.notices,
    required this.announcements,
    required this.audit,
    required this.health,
    required this.logs,
    required this.expenses,
    required this.saved,
    required this.packing,
    required this.training,
    required this.lessons,
  });

  final List<AppUser> users;

  /// The ones organisers have sent in. The rest come from the catalogue.
  final List<Trek> treks;
  final List<Batch> batches;
  final List<Booking> bookings;
  final List<Post> posts;
  final List<TrailReport> trailReports;
  final List<Review> reviews;
  final List<RoomMessage> messages;
  final List<Incident> incidents;
  final List<Approval> approvals;
  final List<Notice> notices;
  final List<Announcement> announcements;
  final List<AuditEntry> audit;
  final List<HealthReading> health;
  final List<TrekLog> logs;
  final List<Expense> expenses;

  // By user id

  final Map<String, Set<String>> saved;
  final PackingByTrek packing;
  final Map<String, Set<String>> training;
  final Map<String, Map<String, int>> lessons;
}

/// Builds the demo world as it stands at [now].
///
/// The same moment always gives the same world, because only what has changed
/// is saved: after a restart the rest is built again and has to match. Nothing
/// in it sends anyone to a trek that is closed.
SeedWorld seedWorld(DateTime now, {List<Trek> catalog = catalogTreks}) {
  final when = Moments(now);
  final treks = [
    for (final trek in catalog)
      if (trek.status == TrekStatus.live && !trek.isClosed) trek,
  ];
  final people = seedPeople(when);
  final batches = seedBatches(when, treks);
  final bookings = seedBookings(when, batches, treks, people);
  final logs = seedLogs(when, batches, bookings, treks);
  final users = [
    for (final user in people)
      user.id == DemoAccounts.member ? user.copyWith(xp: _xpOf(user.id, bookings, logs)) : user,
  ];
  final health = TrailHealth(
    when,
    batches.onTrail,
    treks.firstWhere((trek) => trek.id == batches.onTrail.trekId),
  );
  final drafts = seedDrafts(catalog);
  final announcement = seedAnnouncement(when);
  return SeedWorld(
    users: users,
    treks: drafts,
    batches: batches.all,
    bookings: bookings,
    posts: seedPosts(when, batches, treks),
    trailReports: seedTrailReports(when, catalog),
    reviews: seedReviews(when, catalog, users, logs),
    messages: seedRooms(when, batches),
    incidents: seedIncidents(when, batches, health, treks, users),
    approvals: seedApprovals(when, drafts),
    notices: seedNotices(
      when,
      batches: batches,
      bookings: bookings,
      treks: treks,
      drafts: drafts,
      logs: logs,
      announcement: announcement,
    ),
    announcements: [announcement],
    audit: seedAudit(when, batches, treks, users, announcement),
    health: health.readings(bookings),
    logs: logs,
    expenses: seedExpenses(when, batches, bookings),
    saved: seedSaved(when, batches, treks),
    packing: seedPacking(batches, treks),
    training: seedTraining(),
    lessons: seedLessons(),
  );
}

/// What someone would have earned by doing what the seeds say they did.
int _xpOf(String userId, List<Booking> bookings, List<TrekLog> logs) {
  final booked = bookings.where((booking) => booking.userId == userId && !booking.isCancelled);
  final walked = logs.where((log) => log.userId == userId);
  return Xp.trailReady +
      booked.length * Xp.booking +
      walked.fold(0, (sum, log) => sum + Xp.forLog(log));
}
