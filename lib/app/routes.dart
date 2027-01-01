/// Every path in the app, in one place. Features link to each other through
/// these, never by importing one another's screens.
abstract final class Routes {
  // Arriving
  static const splash = '/';
  static const welcome = '/welcome';

  /// The same story for someone who is signed in and wants to see it once more.
  static const welcomeAgain = '/welcome/again';
  static const signIn = '/sign-in';
  static const match = '/match';
  static const trailReady = '/trail-ready';

  /// The same page with one of its four questions already open.
  static String trailReadyAt(String step) => '$trailReady?step=$step';

  /// The same page for someone who wants to book the trek with [trekId], which is
  /// where it leads at the end.
  static String trailReadyFor(String trekId) => '$trailReady?trek=$trekId';

  /// Shown by the app itself whenever someone's role changes.
  static const roleArrival = '/role-arrival';

  /// The same for someone who became a member to book the trek with [trekId].
  static String roleArrivalFor(String trekId) => '$roleArrival?trek=$trekId';

  // Shell tabs. Each role sees its own five.
  static const home = '/home';
  static const explore = '/explore';
  static const trail = '/trail';
  static const campfire = '/campfire';
  static const you = '/you';
  static const learn = '/learn';
  static const roster = '/roster';
  static const field = '/field';
  static const incidents = '/incidents';
  static const batches = '/batches';
  static const desk = '/desk';
  static const catalogue = '/catalogue';
  static const approvals = '/approvals';
  static const safety = '/safety-desk';
  static const people = '/people';

  /// A tab that belongs to other roles, opened as a page on top. Nobody has to
  /// call this: going to the tab itself leads here when it is not one of yours.
  static String visit(String tab) => '$home/visit$tab';

  // Finding a trek
  static const season = '/season';
  static const longWeekends = '/long-weekends';
  static const saved = '/saved';
  static String compare(String a, String b) => '/compare?a=$a&b=$b';
  static String trek(String id) => '/trek/$id';
  static String route(String id) => '/trek/$id/route';
  static String weather(String id) => '/trek/$id/weather';

  // Going on one
  static String book(String trekId, {String? batchId}) =>
      '/trek/$trekId/book${batchId == null ? '' : '?batch=$batchId'}';
  static const trips = '/trips';
  static String pass(String bookingId) => '/trips/$bookingId';
  static String split(String bookingId) => '/trips/$bookingId/split';
  static String room(String batchId) => '/batch/$batchId/room';

  // On the mountain
  static const sos = '/sos';
  static const altitudeCheck = '/altitude-check';
  static const lantern = '/lantern';
  static const compass = '/compass';

  /// The stars over the trek with [trekId], or over the next one.
  static String sky([String? trekId]) => trekId == null ? '/sky' : '/sky?trek=$trekId';
  static const helplines = '/helplines';
  static String recap(String logId) => '/recap/$logId';

  // Getting ready
  static const prepare = '/prepare';
  static String packing(String trekId) => '/prepare/packing/$trekId';
  static String permits(String trekId) => '/prepare/permits/$trekId';
  static const training = '/prepare/training';
  static String lesson(String id) => '/lesson/$id';

  // Community
  static const compose = '/compose';
  static String post(String id) => '/post/$id';
  static const buddies = '/buddies';

  // You
  static const passport = '/passport';
  static const journal = '/journal';
  static String journalEntry(String logId) => '/journal/$logId';
  static String certificate(String logId) => '/certificate/$logId';
  static const editProfile = '/profile/edit';
  static const apply = '/apply';
  static const notifications = '/notifications';
  static const settings = '/settings';
  static const credits = '/credits';

  // Leader
  static const scan = '/leader/scan';
  static String health(String batchId) => '/leader/health/$batchId';
  static String headcount(String batchId) => '/leader/headcount/$batchId';
  static String briefing(String batchId) => '/leader/briefing/$batchId';
  static String incident(String id) => '/incident/$id';

  // Organiser
  static const newBatch = '/organiser/batch/new';
  static String editBatch(String id) => '/organiser/batch/$id';
  static const studio = '/organiser/studio';
  static const assign = '/organiser/assign';
  static const payouts = '/organiser/payouts';

  // Admin
  static String person(String id) => '/admin/person/$id';
  static const moderation = '/admin/moderation';
  static const broadcast = '/admin/broadcast';
  static const controls = '/admin/controls';
  static const audit = '/admin/audit';
}
