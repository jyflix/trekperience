# Design guide

Trekperience is a trekking app for India. It should feel like a well-kept trail: quiet, clearly marked, and now and then it opens on to a view. Read this before building a screen. `docs/ARCHITECTURE.md` says where code goes, `docs/DATA.md` what the store can do.

## The idea

Indian roads are marked by painted milestones, and the colour of the cap tells you which road you are on. Here the cap tells you who you are: explorer orange, member yellow, leader green, organiser blue, admin black.

- **The interface is snow and ink.** One colour, sun yellow, marks the one thing to do next. All other colour comes from the country itself: the dioramas, the map, the flags.
- **The milestone outline (`StoneBorder`) is the signature shape.** Use it for a trek, a stamp, a person or a milestone. Never as a generic card.
- **No photographs.** Every trek has a `SceneSpec`, drawn live by the scenery engine.

## Rules for every screen

**One job.** A screen answers one question or does one thing. Say it in the title. Put the main action, if there is one, in a `SunButton` at the bottom (`TrailPage.bottom`). One `SunButton` per screen; everything else is a `QuietButton`, a row or an icon.

**Whitespace before boxes.** Separate groups with space and a `SectionTitle`. Use `Panel` only when the group is a single object. Never nest panels. No decorative gradients, glows, drop shadows or coloured left borders.

**Vary the composition.** Do not stack identical cards. Lead with the most useful thing at a size that says so, then let the rest get quieter.

**Type carries hierarchy.** Use `Type.*` only, tinted with `.ink(context)`, `.soft(context)`, `.faint(context)` or `.copyWith(color:)`. Numbers that matter use `Type.figure(size)` or a `Figure`. Sentence case everywhere. No all-caps labels, no letter-spaced eyebrows.

**Real content.** Everything on screen comes from the store or the catalogue. No lorem, no invented statistics, no dead buttons. If something cannot work without a server, do the local part and say plainly that it is a demo.

**Every state.** Design the empty, loading, error, full, closed and not-allowed states. `EmptyState` says what belongs here and how to start. Permission problems explain who can do it.

**Both themes, all sizes.** Colours come from `context.palette` and nowhere else (scenery and the painted milestone are the exceptions). Nothing may overflow at 320 px wide, or at text scale 1.6.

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
- Lists and sections: wrap the children of a page in `Ascend.all([...])`. Anything that draws itself (chart, ring, profile, counter) goes in `Reveal`.
- Haptics through `Haptics`: `tick` while choosing, `tap` on press, `land` when something settles, `strike` for SOS and stamps.
- `Motion.reduced(context)` must turn off anything that loops or travels. Fades may stay. Check it in every `AnimationController.repeat` and every parallax.
- Run animations on `transform`, `opacity` and painters. Use `repaint:` listenables instead of `setState` per frame, and put `RepaintBoundary` around anything that animates on its own.
- Start a repeating controller only while visible: `TickerMode` already pauses hidden tabs, so never use a `Timer` for animation.
- Dispose every controller, notifier, subscription and timer.

## Accessibility

Every control is at least 46 px, has a label a screen reader can say, and works without colour. Painted widgets get `Semantics`. Gestures such as dragging the sun or flipping the pass need a button or an increase/decrease action that does the same. Status always has a word or an icon as well as a colour.

## Parts

Import `package:material_ui/material_ui.dart`, **never** `package:flutter/material.dart`. Use these parts before writing your own, and write your own where a screen deserves one.

### Frames (`core/ui/layout.dart`, `core/ui/scene_header.dart`)

- `TrailPage({title, lede, children, actions, bottom, spacing, controller})`: every pushed screen. Back button, big title that shrinks into the bar, margin of `Space.gutter`.
- `TabPage({title, lede, children, slivers, header, actions, onRefresh})`: the root of a tab. It leaves room for the ridge bar. It shows a back button by itself when it was opened as a page. Pass a `SceneHeader` as `header` for a diorama on top, `onRefresh` for the sunrise pull.
- `SceneHeader({scene, title, kicker, detail, actions, hour, height, foot, trekker, moonPhase, onBack, wrapScene})`: a sliver. A scene that folds into a slim bar; the page cuts into it as the nearest ridge. It also sets the status bar icons.
- `sceneBars(scene, [hour])`: status bar icons for any other scene that reaches the top of the screen, as the value of an `AnnotatedRegion`.
- `RidgeEdge({color, seed})`: that same ridge line, for any other place where a diorama meets the page. Lay it over the scene's lower edge; never let a scene end in a straight cut.
- `BottomDock`, `SectionTitle(title, {action, onAction})` (the action goes below when both do not fit), `Panel({child, onTap, color})`, `RowGroup(children: [TrailRow(...)])`, `TrailRow({title, detail, icon, leading, trailing, onTap, danger})`, `Figure({value, unit, label})`, `EmptyState({title, message, action, onAction, scene})`.
- `showTrailSheet(context, title:, builder:, tall:)` for choices and short forms, `showToast(context, message, {icon, action, onAction})`.

### Controls (`core/ui/controls.dart`)

`SunButton`, `QuietButton`, `RoundAction({icon, label, onPressed, onScene, active, badge})`, `PickChip({label, picked, onTap, icon})`, `Tag(label, {tone, icon})`, `Segments<T>({options, value, onChanged})` (turns into wrapping chips when a word does not fit), `Entry({label, controller, hint, help, error, prefix, keyboard, lines})`, `CountStepper`, `Picks<T>({label, options, isPicked, onPick, error, more})` (`core/ui/picks.dart`) for a question answered with chips, `MobileEntry({label, controller, error, help, isMine})` (`core/ui/mobile_entry.dart`) for an Indian mobile number, with `mobileDigits` and `mobileProblem` to read and check it. `RelationPicks` and `BloodGroupPicks` (`common/person_questions.dart`) ask the two questions every form about a person has. For switches use Material's `Switch` in a `TrailRow.trailing`; it is themed.

### Milestones (`core/ui/milestone.dart`)

- `RoadStone({cap, width, height, capShare, onCap, child, unpainted, planted})`: a painted stone. Changing `cap` brushes the new colour on.
- `Avatar({initials, role, size})`, `AvatarStack(people:)`, and from `common/person.dart` `PersonAvatar(userId)` and `PersonRow(user:)`.
- `StoneRoad({stops: [RoadStop(label, {done, detail, icon, onTap})], at, cap})` (`core/ui/stone_road.dart`): three to five steps as stones along a road. Done is painted, the sun stands behind the next one, and the road is walked up to it. Use it wherever something moves through stages, so that they look the same everywhere.
- `Peaks({level, label})` for difficulty, `SeasonStrip({best, avoid, now, t})` for months.

### Treks (`common/`)

- `TrekStone({trek, width, height, note, noteTone, canSave})`: the signature card, with the heart on its shoulder. Opening it grows the scene into the trek page. A closed trek says so by itself when there is no other `note`.
- `Shouldered({child, badge})`, `StoneBadge`, `StoneHeart` (`common/stone_badge.dart`): a round button on the shoulder of any other stone.
- `AccessNote(trek, {lines})`: whether a trek can be walked, as of which day, and why. `showReviewSheet(context, trek, {mine})`: the one place to write or change a review.
- `StoneRail({treks, noteFor})`: a horizontal road of stones with parallax. Full width: put it in `slivers` or undo the margin. `noteFor` is `(Trek) => ({String text, Tone tone})?`, for example `(t) => (text: '3 seats left', tone: Tone.warn)`.
- `TrekLine({trek, onTap, trailing, detail})`: one line, for results and pickers.
- `TrekFacts(trek:)`, `AltitudeFigure(metres)`, `SaveButton(trekId:)`, `pickTrek(context, {title, where})`.
- `SceneHero.page(trekId:, scene:, child:)` on the trek page, so the card's scene lands there.
- `StampMark({trek, date, times, size})` and `StampArt` (`common/stamp_art.dart`): the stamp a finished trek leaves, drawn from its region, shape and day, and the same wherever it is struck. `common/passport_paper.dart` is the page under it. A simulated walk leaves only `pencilStamp`, the outline.
- `role.scene` (`common/role_scene.dart`), `showAccountSwitcher(context)`.
- `Announcements({padding})`: admin banners, for home screens. `WeatherGlyph(kind, {size, night, alive})`: moving weather.
- `SnugText(text, style:)` (`core/ui/snug_text.dart`): narrows its letters before cutting anything off. Use it for trek and place names in a fixed width. With `lines: 2` words wrap but never split, and with `lines: null` they take as many lines as they need.
- `TrailMark({height, t})` (`core/ui/trail_mark.dart`): the app's own mark. `t` paints it from nothing to done.

### Scenery and maps

- `Diorama({scene, hour, shift, alive, trekker, moonPhase})`. `hour` can change every frame, `trekker` 0-1 walks a party up the path. Use `alive: false` in lists. Wrap in `TiltBuilder` for parallax.
- `IndiaMap({pins, selected, onPin, lit, heat, onState, onPlace, focus, onLook, interactive, drawIn})`. Inside anything that scrolls, one finger belongs to the page until the map is zoomed in, and two belong to the map; give `onLook` back as `focus` there. Use `interactive: false` when there is nothing to zoom in on. `lit` and `heat` use state codes from `IndiaGeometry.codeOf(stateName)`.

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
- `Phone.torch(on)` → `Future<bool>`, the phone's own torch. False when it has none or the camera is using it, so say so instead of pretending.

## State

Screens are `ConsumerWidget` or `ConsumerStatefulWidget`. Watch providers with the narrowest `select` that works. Every write goes through a store notifier, which checks permissions again and throws `StoreRefusal` or `PermissionDenied`; wrap calls in `attempt(context, () => ...)` or `attemptDo`. Get the time from `ref.read(clockProvider)()`, never `DateTime.now()`. Do not keep a second copy of store data in a `State`; keep only what is half-typed.

## Going places

`context.push(Routes.trek(id))` for anything you come back from, `context.go(Routes.home)` to change tab. Paths come from `Routes`; features never import each other. Ending a flow: `context.go` to where the result lives. Pages already animate: pushes climb in, full-screen takeovers clear like fog. A tab that belongs to other roles (Explore, Learn, Campfire, and Trail for leaders) opens as a page with a back button, so linking to it always works. For a path you only know at run time, such as a notice's, use `openRoute(context, path)` (`common/open_route.dart`).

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

Look at the pictures. Day and dark, top and scrolled, a small phone (`Size(320, 640)`), text scale 1.6, the empty state. Fix what looks wrong, then look again.

## Before you call it done

- `dart analyze` is silent for your files.
- You have looked at a picture of every screen you built, in both themes.
- Every button does something real.
- Every animation stops with reduced motion, and nothing leaks.
- A widget test covers the one thing that must not break.
