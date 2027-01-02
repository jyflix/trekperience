# Design guide

Trekperience is a trekking app for India. It should feel like a well-kept trail: quiet, clearly marked, and now and then it opens on to a view. Read this before building a screen. `docs/ARCHITECTURE.md` says where code goes, `docs/DATA.md` what the store can do.

## The idea

Indian roads are marked by painted milestones, and the colour of the cap tells you which road you are on. Here the cap tells you who you are: explorer orange, member yellow, leader green, organiser blue, admin black.

- **The interface is snow and ink.** One colour, sun yellow, marks the one thing to do next. All other colour comes from the country itself: the dioramas, the map, the flags.
- **The milestone outline (`StoneBorder`) is the signature shape.** Use it for a trek, a stamp, a person, a milestone or the small mark on a notice. Never as a generic card.
- **No photographs.** Every trek has a `SceneSpec`, drawn live by the scenery engine.

## Rules for every screen

**One job.** A screen answers one question or does one thing. Say it in the title. Put the main action, if there is one, in a `SunButton` at the bottom (`TrailPage.bottom`). One `SunButton` per screen; everything else is a `QuietButton`, a row or an icon.

**Whitespace before boxes.** Separate groups with space and a `SectionTitle`. Use `Panel` only when the group is a single object. Never nest panels. No decorative gradients, glows, drop shadows or coloured left borders.

**Vary the composition.** Do not stack identical cards. Lead with the most useful thing at a size that says so, then let the rest get quieter.

**Type carries hierarchy.** Use `Type.*` only, tinted with `.ink(context)`, `.soft(context)`, `.faint(context)` or `.copyWith(color:)`. Numbers that matter use `Type.figure(size)` or a `Figure`. Sentence case everywhere. No all-caps labels, no letter-spaced eyebrows.

**Real content.** Everything on screen comes from the store or the catalogue. No lorem, no invented statistics, no dead buttons. If something cannot work without a server, do the local part and say plainly that it is a demo.

**Every state.** Design the empty, loading, error, full, closed and not-allowed states. `EmptyState` says what belongs here and how to start. Permission problems explain who can do it.

**Both themes, all sizes.** Colours come from `context.palette` and nowhere else (scenery and the painted milestone are the exceptions). Nothing may overflow at 320 px wide, or with letters at twice their size.

## Words

Plain, concrete, warm, Indian English. Write like a good trek leader talks.

- Say what happens: "Book 2 seats", not "Proceed". A button keeps its name through the flow: "Book" ends in "Booked".
- No exclamation marks, no hype ("amazing", "unforgettable", "epic"), no "Oops". No em dashes in copy.
- Errors say what went wrong and what to do. Store refusals already do; show `StoreRefusal.message` as it is (that is what `attempt` does).
- Use the words Indian trekkers use: batch, leader, offloading, base camp, bugyal, nala, rucksack. Kudos is "Shabash". The community is the "Campfire".
- Dates `Fri, 1 Jan`, money `₹12,500`, heights `3,810 m`. Temperatures `−3°` and `−3 °C` (`Format.degrees`, `Format.celsius`), with a real minus. Always through `Format` and `ref.altitude(m)` (`common/units.dart`), which respects the feet setting.
- Names of places may appear in Devanagari with `Type.hindi(size)` beside the Latin name, never instead of it.
- Anything simulated is labelled where it happens: demo OTP, demo payment, sample people, estimated weather.
- Health: this is a symptom check, never a diagnosis. Use the text in `data/catalog/safety_data.dart` word for word. No medicine doses.

## Motion

Motion explains: where something came from, what changed, how far along you are. Each screen gets **one** memorable movement; everything else is quiet.

- Timings and curves only from `Motion`. Arrive with `Motion.ascend`, leave with `Motion.descend`, travel with `Motion.cross`, land with the spring `Motion.give`.
- Lists and sections: wrap the children of a page in `Ascend.all([...])`. It is for the opening of a page: whatever a list builds once somebody has scrolled is simply there. Anything that draws itself (chart, ring, profile, counter) goes in `Reveal`.
- Haptics through `Haptics`: `tick` while choosing, `tap` on press, `land` when something settles, `strike` for SOS and stamps.
- `Motion.reduced(context)` is true when the app's own switch or either phone's asks for it (Android's "Remove animations", iOS's Reduce Motion). It must turn off anything that loops or travels. Fades may stay. Check it in every `AnimationController.repeat` and every parallax.
- Run animations on `transform`, `opacity` and painters. Use `repaint:` listenables instead of `setState` per frame, and put `RepaintBoundary` around anything that animates on its own.
- Start a repeating controller only while visible: `TickerMode` already pauses hidden tabs, so never use a `Timer` for animation.
- Dispose every controller, notifier, subscription and timer.

## Two things at once

People tap twice from habit, or because their hands shake with cold. They go back while something still moves, a call comes in with a thumb on the slide, the phone is turned over half-way. Ask of every screen what happens then. Nothing may happen that nobody asked for, and nothing they did may be lost.

- **A second tap belongs to the first.** `SecondTap` stands around the whole app and takes it away when something else has come up under the finger within 350 ms. Only the tap: a thumb that picks a filter and scrolls on from there does scroll, and whoever taps on and on is heard after 0.7 s. Flutter takes two buttons for one when they follow each other in the same place, so a `Pressable` is told apart by its `label`. Give it a `name` when the words alone do not say that it has become another button, and also when they change and it is still the same one: on a counter every tap is meant. What has to be held, such as SOS, goes in `SecondTap.held`: no finger may be kept from it.
- **What moves is not aimed at.** `HoldStill(of: x)` takes no taps for 400 ms after `x` has changed: a list that closes up, a name that gives way to the next. Where somebody goes down a list one by one, do not close it up after each of them: the roster waits until nobody has been ticked for a while, and then all of them go together. Whatever takes no taps for a moment is in `SecondTap.asleep`, for a tap that nobody has heard is no first one. `QuickTaps` is for a picture that moves when it is tapped, such as a map. Whatever fades out must not answer any more: `plainFade` sees to that, and a fade of your own needs `AnswersWhileHere`.
- **A finger the phone takes away has decided nothing.** `SlideToConfirm` counts when the finger is lifted at its end, and not when a call, the way back or another finger ends it. Whatever you drag yourself has to look out for `onPointerCancel` as well: Flutter ends the drag in the same way for both. Do not wait for the finger to be lifted instead, for two fingers on a trackpad never are, as far as Flutter tells. Where two thumbs work in turn, as with a counter, each of them counts: `Pressable(everyFinger: true)`.
- **What was decided is done first, and shown afterwards.** Write to the store at once. Scroll, paint and celebrate after that, for they may have gone back by then.
- **What comes later asks whether it is still wanted.** After an `await`, a timer or an animation: is the page still the one on top (`ModalRoute.of(context)?.isCurrent`), is it the same person, are they calling for help (`isCallingForHelp` in `app/router.dart`)? Nothing opens over SOS by itself.
- **What is not sent yet is not thrown away.** A page on which somebody writes stands in `AsksFirst({isUnsaved, ask, onBack})` (`common/asks_first.dart`). It asks whoever goes back, and also whoever opens a tab by the icon of the app or a reminder, for that closes every page. If they leave it, the tab opens.
- **Messages stand above the buttons.** A `BottomDock` goes into `Scaffold.bottomNavigationBar`, so that `showToast` keeps clear of it. A message may outlive its page: give its button `undoing(context, (store) => ...)` (`common/attempt.dart`), which needs no page and does nothing for the next person. `dropToasts(ScaffoldMessenger.of(context))` takes back an offer that no longer holds, as when the booking has been paid for.
- **The phone asks one question at a time** and turns down a second one without showing it. Whoever asks again gets the answer to the first: see `PhoneReminderBoard.ask`.
- **Somebody reading and somebody moving** share one finger. An animation that the app plays by itself stops for a touch and stays where it makes sense: at its end, never half-way.

`test/moments/` has a test for each of these that once went wrong. `test/app/restless_test.dart` does things in quick succession, as every role, and fails for a crash, an empty page and an app that no longer answers. `test/app/every_field_test.dart` taps every field there is, and fails when the keyboard covers the line they write on.

## Accessibility

Every control is at least 46 px, has a label a screen reader can say, and works without colour. Painted widgets get `Semantics`. Gestures such as dragging the sun or flipping the pass need a button or an increase/decrease action that does the same. Status always has a word or an icon as well as a colour.

- A `Slider` makes a node of its own, so a label around it is not heard: put both into `MergeSemantics`.
- Words people must read are `ink` or `inkSoft`, also on a button that waits and in the hint of a field. `inkFaint` is for lines and marks.
- Letters grow to twice their size and phones are 320 wide. Words wrap and never split: `SnugText` with `lines: null` wherever a name stands in less than the full width.
- A phone set to bold text gets bold letters. `Type` gives the weight as a `FontWeight` for that reason; a `wght` variation would win over the phone's wish. Whatever measures words before it lays them out asks `style.asThePhoneHasIt(context)`.
- Nothing that is read or pressed gets wider than `Space.widest`. Take the side margin from `Space.pageOf(context)`, which centres a column on a tablet. Only scenes, maps and rows that scroll sideways use the whole width.
- `test/app/every_page_*_test.dart` opens every page as every role and fails for things that do not fit, words broken in two, sliders and buttons without a name, and anything too small to hit.

## Parts

Import `package:material_ui/material_ui.dart`, **never** `package:flutter/material.dart`. Use these parts before writing your own, and write your own where a screen deserves one.

### Frames (`core/ui/layout.dart`, `core/ui/scene_header.dart`)

- `TrailPage({title, lede, children, actions, bottom, spacing, controller})`: every pushed screen. Back button, big title that shrinks into the bar, margins from `Space.pageOf`.
- `TabPage({title, lede, children, slivers, header, actions, onRefresh})`: the root of a tab. It leaves room for the ridge bar. It shows a back button by itself when it was opened as a page. Pass a `SceneHeader` as `header` for a diorama on top, `onRefresh` for the sunrise pull. Without a header its title comes back as a slim bar below the clock once the page has been scrolled.
- Each of their `children` is a block of its own to a screen reader, and so is every text in it, in the order in which they stand. Give one a key when others come and go above it, or it loses what is written in it.
- While the keyboard leaves little room, as on a small phone with large letters, `bottom` steps aside. A page with a `Scaffold` of its own does the same: no dock while `needsRoomToWrite(context)`.
- `SceneHeader({scene, title, kicker, detail, actions, hour, height, foot, trekker, moonPhase, onBack, wrapScene})`: a sliver. A scene that folds into a slim bar; the page cuts into it as the nearest ridge. It also sets the status bar icons. Behind its words it deepens the sky in the sky's own colour, so that they can be read at noon; `test/core/scene_header_test.dart` measures that right at the letters. Any other words on a scene need the same care.
- `sceneBars(scene, [hour])`: status bar icons for any other scene that reaches the top of the screen, as the value of an `AnnotatedRegion`.
- `RidgeEdge({color, seed})`: that same ridge line, for any other place where a diorama meets the page. Lay it over the scene's lower edge; never let a scene end in a straight cut.
- `BottomDock`, `SectionTitle(title, {action, onAction})` (the action goes below when both do not fit), `Panel({child, onTap, color})`, `RowGroup(children: [TrailRow(...)])`, `TrailRow({title, detail, icon, leading, trailing, onTap, selected, danger})` (`selected` for a row in a sheet of choices: it draws the tick and says it), `Figure({value, unit, label})`, `EmptyState({title, message, action, onAction, scene})`.
- `showTrailSheet(context, title:, builder:, tall:)` for choices and short forms. Where a slide on it decides something, `closeSheetSoon(context, answer)` closes it again: after time to read the last words, and without the page below if somebody closes it by hand in that moment. `showToast(context, message, {icon, action, onAction})`, `pickDay(context, question:, from:, until:, today:, picked:)` (`core/ui/pick_day.dart`) instead of `showDatePicker`, which starts its weeks on Sunday and writes the month first.
- `LiveStrip` (`app/live_strip.dart`) lies over the tab bar while a walk or an SOS of one's own is going on. Nothing to do for a screen; the SOS goes first.

### Controls (`core/ui/controls.dart`)

`SunButton`, `QuietButton`, `RoundAction({icon, label, onPressed, onScene, active, badge})`, `PickChip({label, picked, onTap, icon})`, `Tag(label, {tone, icon})`, `Segments<T>({options, value, onChanged})` (turns into wrapping chips when a word does not fit), `Entry({label, controller, hint, help, error, prefix, suffix, button, keyboard, lines, roomBelow})` (`suffix` for a unit, `button` for a round button at its end; a button inside the field itself is lost to screen readers once it scrolls away; `roomBelow` for a field that finds things as they type, so that the keyboard does not hide them), `CountStepper`, `Picks<T>({label, options, isPicked, onPick, error, more})` (`core/ui/picks.dart`) for a question answered with chips, `MobileEntry({label, controller, error, help, isMine})` (`core/ui/mobile_entry.dart`) for an Indian mobile number, with `mobileDigits` and `mobileProblem` to read and check it. `RelationPicks` and `BloodGroupPicks` (`common/person_questions.dart`) ask the two questions every form about a person has. For switches use Material's `Switch` in a `TrailRow.trailing`; it is themed.

### Milestones (`core/ui/milestone.dart`)

- `RoadStone({cap, width, height, capShare, onCap, child, unpainted, planted})`: a painted stone. Changing `cap` brushes the new colour on.
- `Avatar({initials, role, size})`, `AvatarStack(people:)`, and from `common/person.dart` `PersonAvatar(userId)` and `PersonRow(user:)`.
- `StoneRoad({stops: [RoadStop(label, {done, skipped, detail, icon, onTap})], at, cap})` (`core/ui/stone_road.dart`): three to five steps as stones along a road. Done is painted, skipped stays bare, the sun stands behind the next one, and the road is walked up to it. Use it wherever something moves through stages, so that they look the same everywhere.
- `Peaks({level, label})` for difficulty, `SeasonStrip({best, avoid, now, t})` for months.

### Treks (`common/`)

- `TrekStone({trek, width, height, note, noteTone, canSave})`: the signature card, with the heart on its shoulder. Opening it grows the scene into the trek page. A closed trek says so by itself when there is no other `note`. A name that does not fit on one line takes two, and the peaks go under the height where both do not fit: give it about 210 of height at least.
- `Shouldered({child, badge})`, `StoneBadge`, `StoneHeart` (`common/stone_badge.dart`): a round button on the shoulder of any other stone.
- `accessLook(trek, {month})` and `AccessSign(trek)` (`common/access_look.dart`): the one colour, icon and word for closed, restricted, permit only, out of season and open. Given a month with an avalanche alert it says "Avalanche danger". Keep no table of your own. Open is plain, never green, because open is not the same as safe.
- `HeightText(text, {style})`, `ref.heightsIn(text)` (`common/heights.dart`): a sentence from the catalogue with its heights in the unit the person chose, and no unit cut off from its number at the end of a line. Distances stay in metres, and so does what nobody can tell apart.
- `AccessNote(trek)`: whether a trek can be walked, as of which day, and why. It shows the whole first part of the note, and the rest at a tap. Nothing that warns of danger may end in dots: where there is little room, show the `lead` of `splitNote(trek.accessNote)`, never the first lines.
- `HelpButton()` (`common/help_button.dart`): the helplines, in the header of every home, beside the bell. Always there, so that nobody has to look for it. `showReviewSheet(context, trek, {mine})`: the one place to write or change a review.
- `StoneRail({treks, noteFor})`: a horizontal road of stones with parallax. Full width: put it in `slivers` or undo the margin. `noteFor` is `(Trek) => ({String text, Tone tone})?`, for example `(t) => (text: '3 seats left', tone: Tone.warn)`.
- `TrekLine({trek, onTap, trailing, detail})`: one line, for results and pickers.
- `TrekFacts(trek:)`, `AltitudeFigure(metres)`, `SaveButton(trekId:)`, `pickTrek(context, {title, where})`.
- `SceneHero.page(trekId:, scene:, seen:, child:)` on the trek page, so the card's scene lands there. `seen` is how much of it has not been scrolled over, so that going back never covers the words.
- `StampMark({trek, date, times, size})` and `StampArt` (`common/stamp_art.dart`): the stamp a finished trek leaves, drawn from its region, shape and day, and the same wherever it is struck. `common/passport_paper.dart` is the page under it. A simulated walk, or a part of a trek, leaves only `pencilStamp`, the outline.
- `role.scene` (`common/role_scene.dart`), `showAccountSwitcher(context)`.
- `showChoices(context, title:, choices: [SheetChoice({icon, title, detail, danger, then})])` (`common/choice_sheet.dart`): the menu of one thing, such as a message or a post.
- `whoSeesHealth` (`common/who_sees_health.dart`): the one sentence about who reads health notes. Say it wherever they are asked for.
- `Announcements({padding})`: admin banners, for home screens, under a `PausedNote` when the account is paused. `WeatherGlyph(kind, {size, night, alive})`: moving weather.
- `SearchField({controller, hint, shortHint, onChanged, focusNode})` (`core/ui/search_field.dart`): every search. `shortHint` stands in where letters are large.
- `SnugText(text, style:)` (`core/ui/snug_text.dart`): narrows its letters before cutting anything off. Use it for trek and place names in a fixed width. With `lines: 2` words wrap but never split, and close up before the last one is cut, and with `lines: null` they take as many lines as they need.
- `TrailMark({height, t})` (`core/ui/trail_mark.dart`): the app's own mark. `t` paints it from nothing to done.

### Scenery and maps

- `Diorama({scene, hour, shift, alive, trekker, moonPhase})`. `hour` can change every frame, `trekker` 0-1 walks a party up the path. Use `alive: false` in lists. Wrap in `TiltBuilder` for parallax.
- `IndiaMap({pins, selected, onPin, lit, heat, onState, onPlace, focus, onLook, interactive, inPage, drawIn})`. Inside anything that scrolls, one finger belongs to the page until the map is zoomed in, and two belong to the map; give `onLook` back as `focus` there. `inPage: true` leaves one finger to the page closer by as well, for a map in the middle of a long form. Use `interactive: false` when there is nothing to zoom in on. `lit` and `heat` use state codes from `IndiaGeometry.codeOf(stateName)`.

### Data drawn (`core/ui/charts.dart`, `core/ui/elevation_profile.dart`)

`ColumnChart(bars:)`, `RankedBars(rows:)`, `RingGauge({value, child})`, `Sparkline(values:)`, `ElevationProfile({points, progress, onScrub, feet, compact, compareWith})`. They draw themselves in when they appear. One axis only, one measure per chart. Series colours come from `ChartTones.of(context)` in order; status colours are for status.

### Motion (`core/motion/`)

`Grow({child, duration, alignment})` instead of `AnimatedSize`, and `transitionBuilder: plainFade` on every `AnimatedSwitcher` without a transition of its own. Flutter's own break with reduced motion and when somebody goes there and back quickly. A test looks for both.

`controller.glideTo(y)` and `glideIntoView(context, {alignment, policy})` (`core/motion/glide.dart`) for every scroll the app does by itself. Flutter's own `animateTo` and `ensureVisible` leave the whole page deaf until they arrive, its back button included; these stop for a finger, and jump with reduced motion. A test looks for the others.

`Ascend`, `Reveal(builder: (context, t))`, `Pressable({onTap, onLongPress, label, selected, depth, focusRadius})` for anything tappable, `RollingNumber(value, {style, prefix, suffix})`, `SlideToConfirm({label, onConfirmed})` for money and anything hard to undo, `HoldToConfirm({onConfirmed, onHold, builder: (context, held)})` for SOS (`Palette.sos` in both themes). A wait that is a lock and not a movement needs `AnimationBehavior.preserve`, or a phone without animations runs through it in a moment, `PrayerFlags()` (Himalaya) and `PetalFall()` (`buransh` for the Himalaya, `genda` elsewhere) to celebrate, `SunRefresh` (first sliver, or right after a pinned one), `TrailLoader({label})` for waiting, `Landing(builder: (context, landed))` to hold back what a flying hero would cover until it has landed (`SceneHeader` does this by itself when it has a `wrapScene`).

### Leaving the app (`common/outside.dart`)

`Outside.call`, `.sms`, `.map`, `.web`, `.share`, `.sharePicture(context, key, name:)`. All of them fail softly.

### The phone itself (`core/phone/`)

- `ScreenLight({level, enabled, child})` keeps the screen on while its page is showing and sets the brightness to `level` (0 to 1) when given. It lets go by itself when the page closes, is covered or goes to the background. For a pass under a scanner, a lantern, a headcount, an SOS.
- A page that reads a sensor turns its numbers along with the page: `ScreenTurn` in `core/phone/screen_turn.dart`. Tablets may lie on their side.
- `Phone.torch(on)` → `Future<bool>`, the phone's own torch. False when it has none or the camera is using it, so say so instead of pretending.

## State

Screens are `ConsumerWidget` or `ConsumerStatefulWidget`. Watch providers with the narrowest `select` that works. Every write goes through a store notifier, which checks permissions again and throws `StoreRefusal` or `PermissionDenied`; wrap calls in `attempt(context, () => ...)` or `attemptDo`. Get the time from `ref.read(clockProvider)()`, never `DateTime.now()`. Do not keep a second copy of store data in a `State`; keep only what is half-typed.

## Going places

`context.push(Routes.trek(id))` for anything you come back from, `context.go(Routes.home)` to change tab. Paths come from `Routes`; features never import each other. Ending a flow: `context.go` to where the result lives. Pages already animate: pushes climb in, full-screen takeovers clear like fog. A tab that belongs to other roles (Explore, Learn, Campfire, and Trail for leaders) opens as a page with a back button, so linking to it always works. For a path you only know at run time, such as a notice's, use `openRoute(context, path)` (`common/open_route.dart`), which also closes a sheet that is still open over a tab, and lets a page with something unsent ask first. Each page is there once: opening it from itself does nothing.

## Looking at what you built

`flutter test test/shots/<area>_shot.dart` renders screens to `build/shots/*.png` with the real fonts, scenery and seeded data:

```dart
void main() {
  setUpAll(loadFonts);

  testWidgets('home', (tester) async {
    await pumpScreen(tester, const HomeScreen(), as: 'u-ananya');
    await shoot(tester, 'discover_home');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -600));
    await tester.pump(const Duration(seconds: 1));
    await shoot(tester, 'discover_home_scrolled');
  });
}
```

`pumpScreen(tester, screen, {as, now, dark, size, textScale, still, tab, overrides})` from `test/support/app.dart` signs in a demo account, fixes the clock at a winter Saturday morning, and records every navigation in `pushed`. Pass `tab: Routes.home` for screens that sit above the ridge bar, `still: true` for reduced motion. Wait with `letSettle(tester)`, never `pumpAndSettle`: the scenery never stops. Demo accounts: `u-ishaan` explorer, `u-ananya` member, `u-stanzin` leader, `u-meera` organiser, `u-kabir` admin.

Movement is looked at the same way: `Film.start(tester, name)` from `test/support/film.dart` records what happens between `.tap`, `.drag` and `.roll(seconds)` into `build/film/<name>.mp4`. `flutter test test/shots/film_shot.dart && tool/make_tour.sh` makes the moving picture of the README.

Look at the pictures. Day and dark, top and scrolled, a small phone (`Size(320, 640)`), text scale 2, the empty state. Fix what looks wrong, then look again.

## Before you call it done

- `dart analyze` is silent for your files.
- You have looked at a picture of every screen you built, in both themes.
- Every button does something real.
- Every animation stops with reduced motion, and nothing leaks.
- A widget test covers the one thing that must not break.
