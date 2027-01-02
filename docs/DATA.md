# Domain and store: what screens can use

Everything here is in `lib/domain` and `lib/data`. You should not need to open either.

```dart
import '../../domain/domain.dart';          // every model, enum, rule and Role
import '../../data/store/bookings.dart';    // each store file by itself, there is no barrel
import '../../common/attempt.dart';         // runs a mutation and shows the store's "no"

final trips = ref.watch(myTripsProvider);
final booking = attempt(context, () => ref.read(bookingsProvider.notifier).book(batchId: id, people: people));
if (booking == null) return;                // the toast is already up
if (!attemptDo(context, () => ref.read(postsProvider.notifier).toggleShabash(id))) return;
```

- All of it is synchronous and already loaded: no spinners, no `AsyncValue`. Changes save themselves.
- Mutations throw; they never return an error. Wrap every one in `attempt` (returns the value) or `attemptDo` (void).
- The store sends the notices, XP, refunds, audit lines and rating updates itself. Do not repeat them.
- "All" lists (`bookingsProvider`, `incidentsProvider`, `postsProvider`, ...) hold everybody's data. Show the derived ones.
- Time comes from `ref.read(clockProvider)()`, never `DateTime.now()`, so tests and demos can set it.
- `f(id)` below is a family: `ref.watch(rosterProvider(batchId))`.

## When the store says no

`PermissionDenied{role, permission}`: the role lacks the permission shown in [brackets].
`StoreRefusal{reason, message}`: the rules say no. `message` is written for the person: show it as it is. Reasons (`Refusal`):

| Reason | Meaning |
|---|---|
| `signedOut` | nobody is signed in |
| `suspended` | the account is paused. Only an SOS, reading, and cancelling trips of your own still work |
| `switchedOff` | an admin has turned booking, the campfire or sign-ups off |
| `trekClosed` | "<Trek> is closed to trekkers right now." |
| `notFound` | gone, or never was |
| `notYours` | belongs to somebody else |
| `soldOut` | no seat left |
| `tooLate` | right person, wrong moment |
| `changed` | a price or a refund is no longer what they have just read |
| `clash` | collides with something that is already there |
| `invalid` | what was filled in does not work |

Any mutation can also refuse with `suspended`, and with `signedOut` where an account is needed. Below only the others are listed, after `!`.

`guardProvider` → `Guard{user?, role, can(Permission), require(Permission), requireUser(), requireActive()}`. To show or hide a button: `ref.watch(guardProvider).can(Permission.x)`. It knows about suspension, `RolePolicy.can(role, p)` does not.

| Role | Permissions |
|---|---|
| explorer | saveTreks takeLessons raiseSos applyForRole |
| member | explorer + bookTreks trackTreks postStories reviewTreks reportTrail splitExpenses |
| leader | member + viewRoster checkInTrekkers logHealth briefBatch handleBatchIncidents |
| organiser | saveTreks takeLessons raiseSos postStories reportTrail viewRoster briefBatch manageBatches submitTreks assignLeaders manageBookings viewRevenue |
| admin | saveTreks takeLessons raiseSos postStories viewRoster handleBatchIncidents viewRevenue decideApprovals managePeople moderate runSafetyDesk broadcast manageFlags viewAudit |

Organisers and admins cannot book, track or review. Someone signed out counts as an explorer.

## Providers and mutations

### People and session: `session.dart`, `users.dart`
- `sessionProvider` → `Session{userId?, sawWelcome, isSignedIn}`
- `seenRolesProvider` → `Map<String, Role>`, what each person last saw themselves in on this phone: `catchUp()` → what you were, if that has changed since. `app.dart` shows the arrival screen with it
  - `signInAs(userId)` ! notFound. Use this for the demo accounts: their phone numbers cannot be dialled or typed in.
  - `signInWithPhone(phone, [name, city])` → `AppUser`. Finds the account or starts an Explorer ! invalid, switchedOff
  - `signOut()`, `finishWelcome()`
- `currentUserProvider` → `AppUser?` · `roleProvider` → `Role` (explorer when signed out) · `userByIdProvider(id)` → `AppUser?`
- `usersProvider` → `List<AppUser>`
  - `updateMe((me) => me.copyWith(...))`. Role, XP, standing, joined and certifications cannot be changed this way
  - `promoteIfTrailReady()` → `bool`, true when an Explorer has just become a Member. Call it after each Trail-ready step
  - `setRole(userId, role)` [managePeople] ! invalid (your own account), notFound
  - Both this and the next tell whoever relies on the person (`standing.dart`): the trekkers and leaders of an organiser, the organisers of a leader, the organiser and leader of a trekker. The reason stays with the person
  - `setSuspended(userId, bool, {reason})` [managePeople] ! invalid (your own account), notFound. The person reads the reason in a notice
- `normalisePhone(typed)` → `String?`, "+91 98765 43210", or null when it is no Indian mobile number

### Notices, banners, audit: `notices.dart`, `audit.dart`
- `myNoticesProvider` → `List<Notice>`, newest first · `unreadCountProvider` → `int`
- `noticesProvider`: `markRead(id)`, `markAllRead()`. `notice.route` is a path from `Routes`, ready to open
- `activeAnnouncementsProvider` → `List<Announcement>` for this role, most serious first
- `announcementsProvider` → `List<Announcement>`, all of them
  - `publish(level:, title:, body:, audience = {})` → `Announcement` [broadcast]. An empty audience is everyone
  - `withdraw(id)` [broadcast]
- `auditProvider` → `List<AuditEntry>`, newest first. For people with viewAudit

### Treks: `treks.dart`, `reviews.dart`
- `liveTreksProvider` → `List<Trek>` for trekkers, closed ones included (show them as closed) · `trekByIdProvider(id)` → `Trek?`
- `treksProvider` → `List<Trek>`, also paused, in review and rejected
  - `setPaused(trekId, bool)` [decideApprovals, or submitTreks for your own]. Organisers with batches ahead on it hear of it ! notFound, notYours
- `savedTreksProvider` → `Set<String>` of this person: `toggle(trekId)`, `addAll(trekIds)` [saveTreks]
- `reviewsForProvider(trekId)` → `List<Review>`, newest first
- `reviewsProvider`: `add(trekId:, rating: 1-5, text:)` → `Review` [reviewTreks]. A second one replaces your first ! invalid

### Long weekends: `long_weekends.dart`
- `longWeekendsProvider(leave)` → `List<Break>` of the next 365 days: three days off in a row or more, with up to `leave` days of leave to join a holiday and a weekend. Follows `settings.worksSaturdays`
- `Break{from, to, holidays, leave, length, name, gift, days, why(day) → FreeBy}` · `Holiday{name, month, day, followsMoon}`. Say so when a holiday follows the moon: it can move by a day
- The list ships in `catalog/holidays_data.dart` and covers `lastFullYear`; after that only the fixed dates are known

### Batches: `batches.dart`, `batch_views.dart`
- `openBatchesForProvider(trekId)` → `List<Batch>` still to choose from, soonest first, full ones included. Empty for a closed trek, and without the batches of an organiser who is suspended or no longer one (`isLookedAfterProvider(batchId)`)
- `seatsLeftProvider(batchId)` → `int` · `batchByIdProvider(id)` → `Batch?` · `batchesProvider` → `List<Batch>`, all
- `myBatchesProvider` → `List<Batch>` a leader leads or an organiser sells, soonest start first, past ones too · `onTrailBatchProvider` → `Batch?`, the leader's batch of today
- `runsBatchProvider(batchId)` → `bool`, leads or organises it
- `activeLeaderProvider(leaderId)` → `AppUser?`, null when that person was suspended or no longer leads · `leaderlessProvider` → `List<Batch>` of the organiser, ahead or under way, with nobody who can lead them. Ask these and not `batch.leaderId == null`
- `isLeftAloneProvider(batchId)` → `bool`, open, with nobody who looks after it and not walked. For as long as that lasts whoever booked gets all their money back when they cancel
- `leaderOptionsProvider(batchId)` → `List<LeaderOption>` = `({AppUser leader, Batch? busyWith})`, free ones first
- Mutations on `batchesProvider`, for the organiser's own batches:
  - `create(trekId:, start:, days?, capacity:, offlineSeats = 0, priceInr:, meetingPoint:, reportAt = '06:30', note = '', leaderId?)` → `Batch` [manageBatches] ! trekClosed, invalid, clash
  - `update(id, {start, days, capacity, offlineSeats, priceInr, meetingPoint, reportAt, note, leaderId: () => id, reason = ''})` [manageBatches], all of it or nothing. Other days, another time or another place are told to everybody booked and to the leader, old and new, with the reason; what changed goes into the record. After other days `Booking.moved` holds what they were before, and its owner may cancel for all their money for `RefundPolicy.daysAfterMove` = 7 days, at most until the new first day ! notFound, notYours, tooLate, trekClosed, invalid, clash
  - `assignLeader(id, leaderId?)` [assignLeaders]. Null takes the leader off. Whoever comes, whoever goes and everybody booked hear of it, and what the old one pinned in the room comes down ! notFound, notYours, tooLate, invalid, clash
  - `cancel(id, {reason})` [manageBatches], or an admin [managePeople] while the batch is not looked after. Refunds everybody in full. A batch that was walked (`wasWalkedProvider(id)`) can be neither changed nor cancelled, only completed ! notFound, notYours, tooLate
  - `setStatus(id, status)`, its organiser or its leader. Only open → onTrail → completed, except that one whose last day is over can go straight from open to completed when people were checked in to it (`wasWalkedProvider(id)`): they walked, and only a button was missed. Completing stamps passports ! notFound, notYours, tooLate, invalid (starts later), trekClosed

### Bookings and trips: `bookings.dart`, `../fares.dart`
- `myTripsProvider` → `List<Trip>`, soonest start first, past and cancelled too · `nextTripProvider` → `Trip?`, being walked or next up, and only one they go on themselves
- `Trip{booking, batch, trek, bookerGoes, isAhead(now), daysToGo(now)}` · `myBookingsProvider` → `List<Booking>`. A booking may be for friends only, so ask `bookerGoes` before saying “you are going”
- `bookingByIdProvider(id)` → `Booking?` · `batchBookingsProvider(batchId)` → `List<Booking>`, cancelled ones too · `headsProvider(batchId)` → `int`, people booked in the app
- `fareFor(batch, heads:, extras:)` → `Fare`. Exactly what `book` will charge
- Mutations on `bookingsProvider`:
  - `book(batchId:, people:, extras = Extras(), paidWith = 'UPI', sureOfNames = false, promisedInr?)` → `Booking` [bookTreks]. `promisedInr` is the price on the button they press: nobody pays more. Leave `Participant.id` empty, mark yourself `isSelf: true` ! switchedOff, notFound, trekClosed, tooLate, invalid, clash (you already have a seat, you lead the batch, or a name and age is on it twice: `sureOfNames` says these are two people), soldOut, changed
  - `cancel(bookingId, {reason, promisedInr?})` → `int`, the refund in rupees, and never less than the promised one. Your own by `RefundPolicy`, or all of it while the batch is left alone (`isLeftAloneProvider`, and `cancelReason` keeps that), and that also works for a suspended account; the organiser [manageBookings] refunds all, and the reason reaches whoever booked ! notFound, notYours, tooLate, changed
  - `giveUpSeat(bookingId, participantId, {promisedInr?})` → `int`, the refund: the same rule on that head's share of the fare. The others keep their seats and their price; the last seat cancels the booking ! notFound, notYours, tooLate, changed, invalid (only people under 18 would be left)
  - `replacePerson(bookingId, participantId, next, {sureOfNames})` → `Booking`. Nothing to pay, and the code stays. `next.isSelf` is for whoever booked and has no seat yet ! notFound, notYours, tooLate, invalid, clash
  - `checkIn(bookingId, participantId)`, `undoCheckIn(bookingId, participantId)` [checkInTrekkers], the batch's own leader ! notFound, notYours, tooLate
  - `checkInByPass(pass, {batchId})` → `CheckInResult` [checkInTrekkers]. Switch over `CheckInOk(booking)`, `CheckInAlreadyIn(booking)`, `CheckInWrongBatch(batch?)`, `CheckInUnknown()`, `CheckInCancelled(booking)`

### Roster, health, headcounts, room: `roster.dart`, `health.dart`, `headcounts.dart`, `room.dart`
- `rosterProvider(batchId)` → `List<RosterEntry{participant, booking, latest?, checkedIn}>` by name. Empty unless `canViewRosterProvider(batchId)` (its leader, its organiser, admins)
- `batchHealthProvider(batchId)` → `List<HealthReading>`, newest first, for the same people
- `healthProvider`: `add(batchId:, participantId:, spo2:, pulse:, score?, altitudeM:, note = '')` → `HealthReading` [logHealth], the batch's own leader ! notYours, notFound, invalid
- `batchHeadcountsProvider(batchId)` → `List<Headcount{at, byId, total, missing, missingIds}>` + `here`, `everyoneHere`, newest first, for the people who may see the roster · `missingProvider(batchId)` → `List<RosterEntry>`, who the last count missed and nobody has counted since
- `headcountsProvider`: `record(batchId:, here: {participantIds})` → `Headcount` [checkInTrekkers], the batch's own leader. Counts those who have checked in ! notYours, invalid (nobody checked in yet)
- What a leader has begun and not finished (a count, a check, a briefing) is kept per account by `Drafts` in `features/leader/drafts.dart`, each for a while, so that it is there again when the phone closed the app
- `roomProvider(batchId)` → `List<RoomMessage>`, oldest first. Empty for outsiders · `isInRoomProvider(batchId)` → `bool`
  - `ref.read(roomProvider(batchId).notifier)`: `send(text)` → `RoomMessage` ! notYours, invalid · `pin(messageId)` [briefBatch] toggles, and tells everyone who booked ! notYours · `sendPinned(text, {insteadOf: ids, briefing})` → `RoomMessage` [briefBatch] writes and pins in one, and unpins those. `briefing` is the `Briefing{day, start, turnBy?}` it stands for, so that no page has to read it back out of the words ! notYours, invalid

### Incidents and SOS: `incidents.dart`
- `visibleIncidentsProvider` → `List<Incident>` this person should know about, open and worst first · `incidentByIdProvider(id)` → `Incident?` · `mySosProvider` → `Incident?`, your SOS that is still open
- Mutations on `incidentsProvider`:
  - `raise(kind:, severity?, trekId?, batchId?, lat?, lng?, positionAt?, positionWithinM?, altitudeM?, note = '', aboutIds = [])` → `Incident`. `aboutIds` are the participants it is about, kept as far as they are on the batch. Works for anyone, even signed out or suspended. Severity and today's batch are filled in. A second SOS adds to the open one
  - `placeMe(id, lat:, lng:, at:, withinM?, altitudeM?)` keeps the position of somebody's own open call up to date. Only the first one and a move of 500 m or more are written down and told. A move within the doubt about the old position is told as a more exact position, not as a move
  - `advance(id, status, [text])`, an admin or the leader of that batch. Forwards only. Closing it also tells everybody who was called to help, with how it ended ! notFound, notYours, tooLate. Nobody comes because of it: `demoAnswer(call)` is the sentence that says so to whoever called, in the notice and wherever an answer is shown
  - `addNote(id, text)`, anyone who can see it ! notFound, invalid · `markSafe(id)`, the person who raised it ! notFound, notYours

### Campfire: `posts.dart`, `trail_reports.dart`
- `feedProvider` → `List<Post>`, newest first · `postByIdProvider(id)` → `Post?`, null once taken down unless you wrote it or moderate
- `reportedPostsProvider` → `List<Post>`, most reported first · `hiddenPostsProvider` → `List<Post>`
- Mutations on `postsProvider`:
  - `add(kind = story, text:, trekId?, scene?, photo?, buddy?)` → `Post` [postStories]. `buddy` goes with `PostKind.buddy` and only with it ! switchedOff, invalid
  - `comment(id, text)` → `Comment` [postStories] ! switchedOff, notFound, invalid
  - `toggleShabash(id)`, any account ! notFound · `remove(id)`, your own ! notFound, notYours
  - `report(id, reason)`, any account ! notFound, invalid (your own post)
  - `joinBuddy(id)` [postStories] ! switchedOff, notFound, invalid, tooLate, soldOut · `leaveBuddy(id)` ! notFound, invalid
  - `hide(id, [reason])`, `restore(id)` [moderate] ! notFound. `restore` also keeps a post that was only reported, and clears its reports
- `trailReportsForProvider(trekId)` → `List<TrailReport>`, newest first · `trailReportsProvider` → `List<TrailReport>`
  - `add(trekId:, condition:, text:)` → `TrailReport` [reportTrail]. From a leader it is verified ! invalid · `confirm(id)` [reportTrail] ! notFound, invalid (your own). A leader's makes it verified, but never a sample

### Applications: `approvals.dart`
- `pendingApprovalsProvider` → `List<Approval>`, longest waiting first · `myApprovalsProvider` → `List<Approval>`, newest first · `approvalsProvider` → all
- Mutations on `approvalsProvider`:
  - `applyForRole(role:, note = '', documents = [], company?)` → `Approval` [applyForRole]. Leader or organiser; an organiser needs `company` ! invalid, clash
  - `submitTrek(draft, {note})` → `Trek` in review, with its final id [submitTreks] ! invalid, tooLate (already listed)
  - `decide(id, approved, [reason])` [decideApprovals]. Yes changes the role or puts the trek live ! notFound, tooLate (decided already, or an admin has made them an organiser or an admin since, which an old yes would take away)

### The studio's draft: `studio_draft.dart`
- `studioDraftProvider` → `StudioDraft`, the listing this organiser is writing (`domain/studio/`). One for each account, saved with every change: `change((d) => d.copyWith(...))`, `go(step)`, `reopen(trek)`, `clear()`
- `waitingDraftProvider` → `StudioDraft?`, the same when something in it has not been sent, else null. Name it with `calledSoFar` wherever a way leads to the studio, and call `makeRoom()` before going there, so that a listing that was only looked at is not in the way of a new one

### Journal and passport: `journal.dart`
- `myLogsProvider` → `List<TrekLog>`, newest first, simulated walks too (label them) · `passportProvider` → `Passport`
- Mutations on `journalProvider`:
  - `add(trekId:, startedAt:, duration?, distanceKm?, ascentM?, maxAltitudeM?, notes = '', photos = [], spotted = {}, finished = true)` → `TrekLog` [trackTreks]. What is left out comes from the trek. No XP ! notFound, invalid (in the future)
  - `update(id, (log) => log.copyWith(...))`, `remove(id)`, your own ! notFound
  - `restore(log)` puts back, whole, what `remove` took out ! notYours

### Getting ready: `prepare.dart`, `expenses.dart`
- `preparedTripProvider(trekId)` → `Trip?`, the trip to that trek they get ready for: the next one they go on themselves. Ticks belong to it, so a second trip to the same trek starts with nothing packed and no permit sorted out, and so do permits when the date moves. Things somebody added themselves stay. Without a trip the ticks belong to the trek, and its first booking takes them over
- `packingListProvider(trekId)` → `List<GearItem>` for the month of the trip, with the sleeping bag they rented if it is warm enough · `packingProvider(trekId)` → `Packing{packed, custom}`, also signed out
  - `ref.read(packingProvider(trekId).notifier)`: `toggle(itemId)`, `addCustom(name)`, `removeCustom(id)`, `reset()`
- `permitsDoneProvider(trekId)` → `Set<String>` of `Permit.name`s this person has sorted out: `toggle(name)`, also signed out
- `gear_for.dart`: `gearFor(trek, month, {days, rented})` → `List<GearItem>`, what the packing list, the rental and a briefing all show. It picks the one sleeping bag that suits `coldestNight(trek, month)` and says so in its `why` · `days` is how long the batch is out, when that differs from the trek · `rentableFor(trek, month)` · `noBagFor(trek, month)` → a sentence when no bag for rent is warm enough · `gearMovedTo(trek, month, picked)` and `gearLeftOut(picked, moved)` for a booking whose date changes · `mustBring(gear)` → the ids nobody goes up without. Home, My trips and the page that gets a trip ready all count by it (`essentialsProvider`), and leave out permits that only some people need (`Permit.isForSome`, `papersProvider`)
- `trainingProvider` → `Set<String>` of done session ids: `toggle(sessionId)` [takeLessons]
- `ClimbPlan(done, daysToGo:)` (`climb_plan.dart`): `route`, the weeks there is time for, `now`, `left` sessions on it, `isReady` once all that fits is done, `isComplete` only after all eight weeks, `weeksLeft`
- `reminderSwitchProvider`, and `remindersAllowedProvider` → whether the phone lets them through, looked up again when the app comes back to the front (`reminders/reminder_board.dart`)
- `learnProvider` → `Map<String, int>`, lesson id to best score: `complete(lessonId, rightAnswers)` → `int`, the XP it earned [takeLessons]
- `expensesForProvider(bookingId)` → `List<Expense>`, newest first
- `expensesProvider`: `add(groupId: bookingId, title:, amountInr:, paidBy:, among:)` → `Expense` [splitExpenses] ! notYours, invalid · `payBack(bookingId, settlement)` → `Expense`, one that `settle` asked for has been paid · `remove(id)` ! notYours. People are ids of participants on the booking

### Money: `revenue.dart` (pure functions, all but the first)
- `booksProvider` → `({List<Batch> batches, List<Booking> bookings})`: an organiser's own, everything for an admin, empty for others
- `takingsOf(booking)` → `int`, without GST and refunds
- `revenueByMonth(bookings, now, {months = 6})` → `List<({DateTime month, int amountInr, int bookings})>`, oldest first
- `occupancy(batches, bookings)` → `List<({Batch batch, int sold, double share})>`, share 0 to 1
- `headsByRegion(bookings, treks)` → `List<({TrekRegion region, int heads})>` · `topTreks(bookings, treks, {take = 5})` → `List<({Trek trek, int heads, int amountInr})>`
- `nextPayouts(batches, bookings, now)` → `List<({Batch batch, DateTime dueOn, int amountInr})>`, soonest first. Paid `payoutAfterDays` = 3 days after the batch is home

### The app itself: `clock.dart`, `settings.dart`, `reset.dart`, `world.dart`
- `clockProvider` → `DateTime Function()` · `todayProvider` → `DateTime`: the app invalidates `clockProvider` when it returns to the front, and whatever watches either of them follows
- `unsentProvider`: words somebody has begun and not sent, `at(place)` and `keep(place, words)`. Gone when another account signs in. A text field takes `KeptWords` (`common/kept_words.dart`)
- `photoErrandProvider` → `PhotoErrand?`: what somebody was doing when they left for the camera. `leave(...)` before it opens, `done()` after. Android may end the app meanwhile; `WaysIn` then takes them back with the photo (`lostPhotosProvider`)
- `settingsProvider` → `AppSettings`: `change((s) => s.copyWith(...))`, `toggleCompare(trekId)` (two at most, a third pushes out the oldest)
- `flagsProvider` → `AppFlags`: `set(flags)` [manageFlags]. Organisers hear when booking closes or opens
- `demoResetProvider` → `await ref.read(demoResetProvider)()`. Signs out and starts the demo afresh from today. Deletes the app's copies of photos (`PhotoShelf` in `data/photos.dart`). Keeps theme, motion and units
- `worldAgeProvider` → `int`, days since the demo world was made. Offer the reset when it is more than a few

## Models

All have `const` constructors with named arguments. `?` can be null, `= x` is the default, the rest is required. Those the store changes have `copyWith`.

### Trek
- `Trek{id, name, devanagari, region, state, district, base, high, days, distanceKm, difficulty, bestMonths, avoidMonths = [], tagline, story, highlights = [], itinerary = [], waypoints, permits = [], flora = [], fauna = [], gettingThere = '', signal = '', water = '', nightTempC, amsRisk, beginnerFriendly = false, safetyNote = '', turnBackBy?, outBy?, access = open, accessNote = '', priceFromInr, scene, status = live, organiserId?, rating = 0, ratingCount = 0, sources = [], checkedOn = ''}`
  - Months are 1 to 12. `organiserId` is null for treks the app ships with. `sources` are URLs, `checkedOn` is the day they were read, "2027-01-01"
  - `routeKm`, `ascentM`, `isInSeason(month)`, `isClosed`, `waypointAfter(km)` → `Waypoint?`, `altitudeAt(km)` → `double`, smooth
  - `driveFrom` → `String?`, the town the first day's drive leaves from, null when the walk begins where you meet · `wayOut` → `Waypoint?`, where the walk comes out when that is not where it went in
  - Looking for one by what somebody typed (`domain/trek_search.dart`): `trekAnswers(trek, typed)` for lists, `trekIsCalled(trek, typed)` for the name alone, `nearestName(treks, typed)` → `Trek?` for "Did you mean". They read Devanagari, other names, towns, states and months, and forgive spellings and slips
  - `walkingTime(fromKm, toKm)`, `hoursOnFoot` → `Duration`, estimates fitted to the trek's own itinerary
- `GeoSpot{name, altitudeM, lat, lng}` · `Waypoint{name, km, altitudeM, kind}` · `TrekDay{day, title, km, hours, fromM, toM, note = ''}` · `Permit{name, where, note = ''}`

### Batch, booking, money
- `Batch{id, trekId, organiserId, leaderId?, start, days, capacity, offlineSeats = 0, priceInr, status = open, meetingPoint, reportAt = '06:30', note = ''}` + `end`, `isOver`, `dayNumberOn(date)` → `int?`, `overlaps(other)`, `meetingPlace`, the town at the end of `meetingPoint`
- `Booking{id, code, userId, trekId, batchId, people, extras, fare, status, paidWith, createdAt, checkedInIds, cancelledAt?, refundInr?, cancelledById?, cancelReason?, former, moved?}` + `heads`, `isCancelled`, `everyoneIn`, `leadName`, `bookerGoes`, `cancelledByOther`, `paidInr` and `returnedInr` (with the seats given up), `everyoneEver`. `former` is `List<FormerSeat{person, at, fare?, refundInr, takenBy}>`, seats given up or passed on. `moved` is `TripMove{start, days, reason, freeUntil}` + `end`, the days as they were before the organiser last changed them. Codes look like `TRK-7KQ2M`
- `Participant{id = '', name, age, phone = '', bloodGroup?, isSelf = false, healthNote, emergency?}`. The last two are for a companion; the booker's own are on their profile. Only the roster's readers see them
- `Extras{offloading = false, transport = false, gearIds = {}}` + `isEmpty`. They apply to everyone on the booking
- `Fare{base, extras, discount, gst}` + `total` · `Fare.gstPct` 5, `offloadPerDayInr` 350 a rucksack, `transportInr` 1200 a person, `groupDiscountPct(heads)` 5 from 4 people, 10 from 6
- `RefundPolicy.bands` → `[RefundBand{minDays, percent}]` 30+ days 95, 15+ 70, 7+ 40, else 0 · `percentFor(start, now)` · `refundFor(total, start, now, {cancelledByOrganiser, noOrganiser, freeUntil})`
- `BoardingPass{code, batchId, trekId, start, heads, leadName}` · `BoardingPass.of(booking, batch).encode()` is the QR text · `BoardingPass.tryParse(text)` → null when it is not ours or was altered
- `Expense{id, groupId, title, amountInr, paidBy, among, at, isPayback}` · `balances(expenses, people)` → `Map<String, int>`, what each is owed (minus: owes) · `settle(expenses, people)` → `List<({String from, String to, int amountInr})>`, the fewest payments

### People
- `AppUser{id, name, phone = '', city = '', role = explorer, joined, bio = '', bloodGroup?, emergency?, healthDeclared = false, healthNote = '', idProof?, hasPromised = false, promisedOn?, experience = first, fitness, suspended = false, company?, certifications = [], languages = [], xp = 0}` + `firstName`, `initials`. `idProof` is the kind of ID, never its number. `promisedOn` is null for a promise from before the date was kept. `copyWith(bloodGroup: () => null)` takes the group back
- `EmergencyContact{name, phone, relation = ''}` · `Fitness{run5kMinutes?, activeDays = 0, highestSleptM = 0, longestWalkKm = 0}`
- `TrailReady.of(user)` → `{profile, emergency, health, id}`, four bools + `done` 0-4, `complete`. Profile is name, phone and city; id is the kind of ID and the promise
- `ReadinessScore.forTrek(user, trek)` → `{score 0-100, parts, weeksToReady, isReady, label}` · `parts` are six `({String label, int score, String hint})` · `readyAt` 80
- `Approval{id, kind, userId, trekId?, company?, note, documents, submittedAt, decision, decidedById?, decidedAt?, reason}` + `isPending`

### On the mountain
- `LakeLouise{headache = 0, stomach = 0, fatigue = 0, dizziness = 0}`, each 0-3 + `total`, `hasAms`, `hasSevereSymptom`, `severity`, `advice` · `LakeLouise.redFlags`, always show it beside the score
- `HealthReading{id, batchId, participantId, participantName, spo2, pulse, score?, altitudeM, at, byId, note}` + `lowOxygen`, `fastPulse`, `needsAttention`
- `Incident{id, kind, severity, reporterId, reporterName, trekId?, batchId?, lat?, lng?, positionAt?, positionWithinM?, altitudeM?, note, aboutIds, aboutNames, status, events, createdAt, isDrill}` + `who` (the people it is about, or whoever raised it when it names nobody), `isAboutOthers`, `isOpen`, `hasPosition`, `movedTo(…)`. Show a position with its hour: `positionWhen` and `positionWithin` in `common/fix_words.dart` · `IncidentEvent{at, byName, byRole, text, status?}`, oldest first
- `Helpline{name, numbers, detail, allDay, states, district?}` + `number`, the best one · `helplinesFor(helplines, trek.state, district: trek.district)` → `List<Helpline>`, best first: 112, the district, the state, then national. `numberFromAfar` → `String?` and `controlRoomFromAfar(lines)` → `({name, number})?` are for somebody at home: short numbers ring wherever the caller is
- `TrekLog{id, userId, trekId, startedAt, duration, distanceKm, ascentM, maxAltitudeM, trace, notes, photos, spotted, viaLive, simulated, finished, startKm, endedAt?, batchId?}`: what was walked in one go, whether that was a whole trek, a day or an hour. `startKm` is where on the route it began, while `trace` counts from its own first step; `WalkedWay(log, trek)` (`lib/domain/walked_way.dart`) knows which places it went past. `endedAt` is set for a recording: when it last went on, not when somebody remembered to end it, `batchId` when a batch wrote it or adopted it. Older logs without the three still read · `TrackPoint{km, altitudeM, t, lat?, lng?}`, `t` in seconds since the start

### Campfire and notices
- `Post{id, kind, authorId, trekId?, text, at, shabash, baseShabash, comments, scene?, photo?, buddy?, reports, takedown?}` + `shabashCount`, `hidden`. `Takedown{reason, byId?, at?}` says why, by whom and when, as far as it was kept. `reports` maps user id to reason, `photo` is a file path
- `Comment{id, authorId, text, at}` · `BuddyPlan{fromCity, date, seats, mode, joined = {}}` + `seatsLeft` · `BuddyPlan.modes` Shared cab, Train, Bus
- `TrailReport{id, trekId, authorId, condition, text, at, confirmedBy, verified, isSample}` · `Review{id, trekId, authorId, rating, text, at, isSample}` · `RoomMessage{id, batchId, authorId, text, at, pinned, briefing?}`
- `Notice{id, userId?, roles?, kind, title, body, at, route?, isSetback?, readBy}` + `isReadBy(userId)`. `isSetback` marks a cancellation or a closure; null in what an older build saved · `Announcement{id, level, title, body, audience, at, byName, active, isSample}` · `AuditEntry{id, at, actorId, actorName, actorRole, text}`
- `isSample` marks what the demo itself put on the pages of a real trek. Say so wherever it is shown, and count with `countWithSamples` (`common/samples.dart`)

### Passport and levels
- **One time on a trek is an `Expedition`** (`lib/domain/models/expedition.dart`), however many recordings it took: the logs of one person on one trek that lie within its days. Somebody who records day by day gets one stamp, one count and one certificate, not three.
  - `isDone`: a finished recording got to the high point, or to the end of the route, or a finished log was written down. `finished: true` alone says only that nobody turned back, so a first day is "a part of the trek". A recording of under .1 km and a simulated walk belong to none.
  - `stampedBy` is the log that got there; its day is on the stamp. `km` and `ascentM` are the sum of the recordings, or the log written down for the whole trek if that says more, never both. `nights` are those between the first and the last recorded day. `asOne` is all of it as one log, for the certificate.
- `Passport{stamps, milestones, totals, expeditions}`, `expeditionOf(logId)` · `Stamp{trekId, logId, date, times}`, newest first · `PassportTotals{treks, km, ascentM, nights, highestM, regions}`
- `Milestone{id, title, detail, cap, progress 0-1, unlockedAt?}` + `unlocked`. All 19 are always listed: `alt-1000` `alt-2000` `alt-3000` `alt-4000` `alt-5000` `km-25` `km-50` `km-100` `km-250` `first-night` `ten-nights` `three-regions` `six-regions` `six-ritus` `monsoon-walker` `fort-keeper` `over-the-pass` `three-lakes` `sharp-eyes`
- `Level.fromXp(xp)` → `{index, name, xp, from, next?, progress 0-1}`: Trailhead 0, Forest line 100, Meadow 300, Base camp 700, High camp 1400, Ridge 2500, Summit 4000
- `Xp`: `booking` 40, `post` 10, `trailReport` 15, `review` 20, `trailReady` 60, `lesson` 20, `rightAnswer` 5, `finish` 50 once for each expedition that is done, `forExpedition(expedition)` for that and the way itself. Recordings and completed batches earn it, a log written by hand does not

### Getting ready, settings
- `GearItem{id, name, category, grams, when, unless = {}, why, rentPerDayInr?, essential, essentialWhen?, comfortC?, worn}`. `essentialWhen` makes it essential on some treks only. `comfortC` is the coldest night a sleeping bag is for, and a list holds one bag. `worn` is on the body, so leave it out of the rucksack's weight · `CustomItem{id, name}`
- `PackingList.forTrek(trek, month, gearCatalog, {nightC, rainPct, rented})` · `PackingList.conditionsFor(trek, month, {nightC, rainPct})` → `Set<GearWhen>`. Screens want `gearFor`, which knows both
- `wholeWeeks(days)` (`dates.dart`) wherever somebody reads how many weeks they have: a begun week does not count
- `TrainingWeek{week, focus, sessions}` · `TrainingSession{id, title, detail, minutes, kind}` · `Lesson{id, title, minutes, cards, quiz}` · `QuizQuestion{question, options, answer, why}`, `answer` is an index
- `AppSettings{themeMode = 'system' | 'light' | 'dark', reduceMotion = false, haptics = true, feet = false, liveWeather = true, worksSaturdays = false, compareIds = []}` · `AppFlags{bookingOpen = true, campfireOpen = true, sosDrill = false, newSignups = true, flips}`, `flips[Flag]` → `({byId, at})`, the last time each was flipped; the store writes it
- Dates: `date.dateOnly`, `plusDays(n)`, `daysUntil(other)`, `isSameDay(other)`. Use these, not `Duration(days:)`

## Enums

With `.label` (shown in quotes where it is not simply the name):
- `Role` explorer, member, leader "Trek leader", organiser, admin + `blurb` · `Difficulty` easy, moderate, difficult, expert · `AmsRisk` none, low, moderate, high
- `TrekRegion` garhwal, kumaon, himachal, kashmir, ladakh, sikkimDarjeeling "Sikkim & Darjeeling", northeast "North-East", sahyadri, westernGhats "Western Ghats", aravalli, islands + `isHimalayan`
- `Access` open, seasonal, permitOnly "Permit only", restricted, closed "Closed for now" · `TrekStatus` live, inReview "In review", paused, rejected "Not approved"
- `BatchStatus` open, onTrail "On trail", completed, cancelled · `BookingStatus` confirmed, checkedIn "Checked in", completed, cancelled
- `ApprovalKind` leaderRole "Trek leader", organiserRole "Organiser", trekListing "New trek" · `Decision` pending, approved, rejected
- `IncidentKind` sos "SOS", altitude "Altitude sickness", injury, lost "Lost or separated", weather, other "Something else" · `Severity` low, medium, high, critical
- `IncidentStatus` raised "Noted", acknowledged "Seen", responding "Answered", resolved "Closed": the same four words on every stone, list and button · `AmsSeverity` none "No AMS", mild, moderate, severe
- `PostKind` story, question, buddy · `TrailCondition` clear, snow, ice, mud, landslide, highWater "High water", closed · `AdvisoryLevel` info, advisory, alert
- `Experience` first "First trek", few "A few treks", seasoned · `TrainingKind` cardio, strength, hike, mobility, rest
- `GearCategory` wear "Clothes", sleep, feet, eat "Food and water", safety, docs "Papers", hygiene, tech "Gadgets"

Without a label: `WaypointKind` village, camp, lake, meadow, pass, summit, water, fort, bridge, viewpoint, beach, monastery · `GearWhen` always, snow, monsoon, high, multiDay, coastal, coldNights, showers, wetForest · `NoticeKind` booking, batch, safety, community, role, tip · `MilestoneCap` orange, yellow, green, blue, black (the paint on Indian milestones).

`Ritu.of(month)` → vasant, grishma, varsha, sharad, hemant, shishir, each with `devanagari`, `english`, `months`, `label`.

## Facts that ship with the app: `lib/data/catalog/`

- `catalogTreks` (use `liveTreksProvider` in screens), `gearCatalog`, `trainingPlan`, `lessons`, `helplines` + `helplinesCheckedOn`, `Scenes.all[trekId]`
- `rules_data.dart`: `rulesFor(trek)` → `List<StateRule{title, text, states, trekId?, url?}>`, `plasticRule`, `rulesCheckedOn`
- `safety_data.dart`, `Safety.`: `symptomCheckIsNot`, `waitBeforeScoring`, `redFlagRule`, `brain` and `lungs` (`{name, what, signs, act}`), `acclimatise`, `hazards`, `imdColours` and `leaveNoTrace` (lists of `{title, text}`), `oximeterSteps` (list of lines), `certifications` (list of `{short, name, about}`), and the sentences `walkTest`, `medicine`, `ladakhArrival`, `oximeterLimits`, `distressCall`, `distressReply`, `helicopterYes`, `helicopterNo`, `helicopterDoNotWave`, `satellite`, `trainingOverview`, `trainingTarget`, `trainingSteppingStone`, `trainingCaution`, `call112`

## Worth knowing

- **Closed treks.** `Access.closed` means nobody may go: no dates, no booking, no new batches, whatever the month. `isInSeason` is only about months, so check `trek.isClosed` before "Go now" or "Book" and show `accessNote`. Trekkers still find these treks, and old logs and reviews stay. `Access.restricted` can be booked in principle, but lead with its `accessNote`.
- **Avalanches.** `avalancheAlert(trek, month)` is true from December to March for a trek whose `accessNote` speaks of avalanches. It comes before the next date and before any advice to go. `splitNote(note)` gives `(lead, rest)`, and the sentence about avalanches is always in the lead.
- **Where facts come from.** Show `trek.sources` and `checkedOn` near access, permits and safety, so people can check for themselves. A source is a link or plain words, because organisers write their own: ask `sourceLink(source)` (`common/source_link.dart`) before opening it. Nobody fills in `checkedOn` for them.
- **Words that leave the app.** Whatever names a batch outside the app ends with `sampleTripNote` (`common/samples.dart`): the departures are made up, and somebody might plan a journey around one.
- **Simulated walks.** A `TrekLog` with `simulated: true` is kept for replay only: no XP, no stamp, no milestone, no totals. Whether someone has walked a trek: `passport.stamps.any((s) => s.trekId == id)`.

## Demo accounts

`DemoAccounts.explorer / member / leader / organiser / admin / all` in `data/seed/people.dart`. Enter with `signInAs`.
The world is built around the current moment, so "today" is always true. Until somebody changes something it is made afresh at each launch.

| Account | Who | What they see |
|---|---|---|
| `u-ishaan` | Ishaan Rao, Bengaluru, explorer | Joined 40 minutes ago. 0 of 4 Trail-ready steps, 0 XP, 2 unread notices, everything else empty |
| `u-ananya` | Ananya Deshmukh, Pune, member | Trail-ready, about 1,300 to 1,500 XP. Next trip in 6 to 12 days with brother Tejas, led by Stanzin: 2 seats, rented gear, 3 shared bills, a busy room, packing a third done. 2 finished trips, 1 more ahead, 1 cancelled with a refund. 5 logs (2 with a live trace, in most months 1 where she turned back), 4 saved treks, 4 training sessions, 2 lessons, 3 unread notices |
| `u-stanzin` | Stanzin Dolma, Leh, trek leader | 3,120 XP; BMC, AMC, WFR. Out today on day 2 with 11 people, 7 checked in. 14 health readings, exactly one person (Harpreet) needs attention. 1 open incident of her own, a room with a pinned note. Leads Ananya's batch next |
| `u-meera` | Meera Negi, Dehradun, organiser | Kedar Ridge Treks. About 12 past batches, today's, and 8 to 32 ahead depending on the month, most still without a leader. Bookings, revenue and payouts to look at. "Phulara Ridge" waits for approval |
| `u-kabir` | Kabir Menon, Kochi, admin | 5 pending approvals of all three kinds. 2 open incidents (a fresh SOS nobody has seen, and Stanzin's) and 3 closed. 2 reported posts, 1 taken down, 1 live banner, 9 audit lines, 40 people |

- On the trail and next: the best trek of the season that is open, then seasonal, then permit only, never restricted or closed. In January that is Brahmatal.
- Nothing is on sale, on the trail or freshly posted on a closed or restricted trek. Past trips there are fine.
- Others: organisers `u-zoya` Chinar Trail House, `u-rohan` Karvi Hill Walks; leaders `u-bikram` `u-pema` `u-farooq` `u-sayali` `u-arjun`; `u-pankaj` is suspended, `u-lucky` posts spam.
- Fixed ids: posts `po-packing` (Ananya's), `po-permits` and `po-shortcut` (reported), `po-tents` (hidden), `po-buddy-1`; incidents `in-sos`, `in-batch`; approvals `ap-nikhil`, `ap-phulara-ridge`, `ap-prabin`, `ap-andharban`, `ap-lalrin`; Ananya's next booking `bk-6`. Batches are `ba-<trek>-<yyyymmdd>`: look them up, do not write them down.

## Weather and sky: `lib/data/weather/`

- `ref.watch(weatherProvider(trekId))` gives an `AsyncValue<WeatherReport?>`. It never fails: no forecast means the last saved one, and after two days the season. `null` only for a trek that does not exist. Ask again with `ref.refresh(weatherProvider(id).future)`; that is what a pull to refresh should do. It asks by itself when the app comes back to the front and the answer is half an hour old or from another day.
- `WeatherReport { now, days, source, fetchedAt, isLive, today, currentDay(now), dayOn(date) }`. For "today" take `currentDay(now)`: the first day of a saved forecast may be yesterday. **Always show where it is from and how old it is**: "Open-Meteo, 10 minutes ago" or "Typical for January. Not a forecast." A forecast is for the trek's high point. A seasonal estimate is one typical day at its high camp, repeated seven times on purpose: show it once, never as a week.
- `WeatherDay { date, kind, minC, maxC, rainPct, windKmh, uv, sunrise, sunset, gustKmh?, rainMm?, snowCm?, at(time) }`. In an estimate `rainPct` is the share of wet days at this time of year: say "about 3 days in 10".
- `WeatherKind` has a `label` and an `air` for `scene.copyWith(air: kind.air)`. `WeatherGlyph(kind)` draws it.
- `trekWindow(report, trek, {on})` gives `TrekWindow { verdict, reasons }` with `Verdict.good / care / avoid` and ready sentences. It goes by the month and the sky and knows nothing of access or avalanches: show a trek's access first.
- `tempAtHeight(tempC, fromM:, toM:)` moves a temperature to another height. Say "about".
- `SunTimes.at(lat, lng, date)` gives `sunrise`, `sunset`, `sunriseAzimuth`, `sunsetAzimuth` (degrees from true north), `daylight`, `isUpAt(time)`. Ridges hide the sun sooner.
- `moonPhaseAt(time)` for `Diorama.moonPhase`, `MoonShape.of(phase).label`, `moonlight(phase)` 0 to 1.
- In tests the app has no internet, so `weatherProvider` gives the seasonal estimate. To show a forecast, override it: `weatherProvider.overrideWith((ref, id) async => report)`.

## Live tracking: `lib/data/live/`

- `liveTrekProvider` is the one walk this phone is recording; `myLiveTrekProvider` is the same when it belongs to the person signed in, and idle otherwise. Screens watch the second one, with `select` where they can: it changes ten times a second on a simulated walk.
- `LiveTrek { phase, trekId, simulated, startedAt, elapsed, km, altitudeM, ascentM, maxAltitudeM, speedKmh, day, hour?, isNight, trace, marks, waterMl, sinceDrink, wantsWater, fix?, trouble?, recovered, alongOf(trek), reachedOn(trek), nextOn(trek) }`. `LivePhase`: `idle, running, paused, arrived` (a simulated walk that reached the end).
- `ref.read(liveTrekProvider.notifier)`: `start(trekId, {simulated, startKm})` returns false when the GPS cannot be used, with `trouble` saying why; `pause()`, `resume()` (also false on trouble), `setPace(1|2|4)` for a simulated walk, `drink(ml)`, `mark(label)`, `finish(complete:)` returns the saved `TrekLog`, `discard()`, `dismissTrouble()`.
- `GpsTrouble`: `off` (location switched off), `denied` (may be asked again), `blocked` (only the phone's settings can change it), `rough` (only an approximate position is allowed, so no walk; an SOS still uses it and says so), `weak` (no clear sky for a minute; the walk goes on). `ref.read(positionSourceProvider).openSettings(trouble)` opens the right settings page.
- `recovered` means the app was closed during the walk and has picked it up again, paused. Say so and offer to go on.
- A finished batch writes the trek down for everybody checked in on it, unless their own recordings hold all of it, or they wrote down themselves that they turned back. A day or an hour recorded on the way takes nothing away.
- `trailOfferProvider` (`features/trail/trail_plan.dart`) is what the trail tab proposes: a trek picked by hand, else their own trip. The choice ends with the account and with every new day of their own trip.
- The trail page stays open to whoever has a walk running, even when their role no longer has the tab, so that they can pause and end it.
- A simulated walk runs through the trek's days and nights in 40 to 90 seconds; its `hour` moves the light. Ended early with "Jump to the end" it is drawn out to the end of the route. It is saved with `simulated: true`, earns no XP and no stamp, and must be labelled as simulated wherever it is shown.
- `Daylight.of(live, trek, now)`: `left` until sunset, `needed` to the next camp or village (`towards`), `spare`, `isDark`, and on day treks `turnBackBy`, the soonest of three hours. `turnFor` says which: an hour in hand before `dark`, before the gate is `closing` (`outBy`), or the trek's `ownHour`. `Trek.turnBackBy` and `Trek.outBy` are the hours in its safety note, "13:00".
- `trek.walkingTime(fromKm, toKm)` and `trek.hoursOnFoot` (`domain/walking_time.dart`): time on foot, fitted to the trek's own itinerary.
- `ref.read(positionSourceProvider).current({ask})` gives one `Fix?` quickly, never one older than `Fix.goesStaleAfter` (30 minutes). `look()` is a stream for as long as a page is open: it never asks for leave, and its first position can be days old. Before a walk call `prepare(toRecord: true)`, which also asks whether the notice may be shown; an SOS leaves that out. Never wait for either before raising an SOS.
- A `Fix` knows its `at`. `isCurrentAt(now)` says whether it may pass for where somebody is, `Fix.better(a, b, now)` which of two says more about now. An older one is only ever "the phone was last at".
- In tests, override `positionSourceProvider` with a fake `PositionSource`. A walk has timers, so finish or discard it before the test ends.
