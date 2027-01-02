# How Trekperience is put together

Flutter app for Android and iOS. Everything runs on the device: there is no server yet. All state lives in one local store that every role shares, so an organiser opening a batch makes it bookable, a booking appears on the leader's roster, and an SOS lands on the admin's safety desk.

## Layout

```
lib/
  app/        entry, router, tabs, role shell, the moment a role changes, and the
              ways in from outside: the icon's shortcuts and reminders
  core/       knows nothing about treks: theme, movement, scenery engine, map,
              ui parts, the phone itself, formatting
  common/     parts that know the store: trek stones, notices, weather, scene hero
  domain/     models and rules. Pure Dart, no Flutter UI, no Riverpod
  data/       catalogue, demo world, store (Riverpod notifiers), weather, live
              tracking, reminders
  features/   one folder per area; screens and their private widgets
test/
  app/        navigation, and every page and every field for every role
  data/ domain/ core/ features/
  moments/    two things at once: a second tap, a call that comes in, a finger
              on something that moves
  shots/      draw screens into build/shots, to look at
integration_test/
              every page on a real phone or an emulator, and what only a phone can
              answer: where it is, reminders, the forecast, the release build
test_driver/  takes the pictures and the notes of that run
tool/         research in JSON and what turns it into the catalogue; icon drawing;
              what GitHub runs on its emulator and its simulator
third_party/  geolocator's Android part with two small additions, and why
```

Rules that keep it simple:

- `domain/` imports nothing from `data/`, `core/ui` or `features/`. It may import `core/scenery/scene_spec.dart`.
- `core/` knows of `domain/` only the five roles (a role is a cap colour) and how India counts its days.
- Features never import other features. They navigate with `Routes` and share state through providers.
- UI imports `package:material_ui/material_ui.dart`. `package:flutter/material.dart` is deprecated.
- State is Riverpod 3 `Notifier`s. Models are immutable with `copyWith`, `toJson`, `fromJson`.
- Time comes from `clockProvider`, never `DateTime.now()` directly, so tests and demos are repeatable.

`test/app/layers_test.dart` fails when one of the first three, or the clock, is broken.

## Roles

| Role | Milestone cap | What they do |
| --- | --- | --- |
| Explorer | orange | New user. Browses, takes the quiz and lessons, completes four trail-ready steps to become a member |
| Member | yellow | Books, packs, trains, tracks live, raises SOS, posts, collects stamps |
| Trek leader | green | Roster, QR check-in, health rounds, headcounts, briefings, batch incidents |
| Organiser | blue | Treks, batches, bookings, leader assignment, payouts |
| Admin | black | Approvals, safety desk, people, moderation, broadcasts, controls, audit |

`RolePolicy` is the single source of truth. Screens use it to decide what to show, and every store mutation calls `guard.require(permission)` before it changes anything.

## Drawing

A phone draws every shape anew in every frame. Flutter's engine keeps nothing, and a `RepaintBoundary` does not change that: it only saves the Dart side from describing the shapes again. Landscapes are made of hundreds of shapes, so this is what keeps them cheap:

- What stands still is drawn once and kept as a picture, with `Plates` (`core/scenery/plates.dart`). A range of hills is one plate for the light that falls on it and is only moved when the phone tilts. Clouds, flags, walkers and water are drawn live on top. The map of India, the milestones and the boarding pass work the same way. Plates wait until a picture has come to rest: while the sun is rising everything is drawn directly. Everything a plate depends on belongs to its subject in `turnTo`. What is left out there can change without the picture following.
- Many little lines go into one `Path` or one `Vertices`. `drawPoints` with `PointMode.lines` costs as much per line as a whole mountain.
- No soft light, overlay or other advanced blending on the screen. Most phones have to copy the whole picture for it. `Light.tied` mixes such a tone into the colours beforehand.
- `saveLayer` and `Opacity` are for what comes and goes, not for what stays. `canvas.faded` opens a layer only while something fades. A colour filter on a single shape is a layer too, so a tinted glow gets its own gradient.

`test/core/plates_test.dart` compares plates with direct drawing for every landform, tilted every way. `integration_test/phone_test.dart` reports how long a phone takes for the frames of each page. The Android emulator on GitHub leaves that out: it has no graphics card, so its times say nothing about a phone.

## Where the phone is

`PositionSource` (`data/live/position_source.dart`) is the only way to a position, and its heights are above the sea on every phone. An iPhone gives them like that. An Android phone counts from the sea or from the ellipsoid that satellites measure from, and does not say which: across India that is 20 to 100 m apart, enough to put the beach at Gokarna 85 m under water or to begin a walk with a climb nobody made. So the app takes the height that is always from the ellipsoid and adds how far the sea lies under it, from a small table (`sea_level.dart`). The plugin does not give that height, which is why a copy of it that does is in `third_party/geolocator_android`. The copy also answers when Android breaks off its question about the position; the original leaves the app waiting for good.

Leave the plugin's own way to the sea, `useMSLAltitude`, switched off. It listens to the satellite receiver's raw sentences, and the whole app waits whenever it starts and stops. On GitHub's emulator Android never answered in four of twenty runs, and the app stood still for good. Without it, twelve runs in a row went through.

## Store

`PersistedNotifier<T>` loads JSON from `JsonStore` on build and writes back on change. `JsonStore` is backed by `shared_preferences` in the app and by a map in tests. Swapping in a backend means replacing these notifiers' load and save, not the screens.

What is kept this way includes health answers and emergency contacts. Android is told to leave the app out of cloud backups and of the copy to a new phone. On an iPhone `shared_preferences` writes to the user defaults, which are part of every iCloud and computer backup, and there is no way to leave them out. So the app does not promise that health answers stay on an iPhone: `whereHealthIsKept` (`common/who_sees_health.dart`) says it for each system. Keeping them out for good means moving them to a file marked `isExcludedFromBackup`, or to the keychain.
