# How Trekperience is put together

Flutter app for Android and iOS. Everything runs on the device: there is no server yet. All state lives in one local store that every role shares, so an organiser opening a batch makes it bookable, a booking appears on the leader's roster, and an SOS lands on the admin's safety desk.

## Layout

```
lib/
  app/        entry, router, role shell
  core/       theme, motion kit, scenery engine, ui kit, util
  domain/     models and rules. Pure Dart, no Flutter UI, no Riverpod
  data/       catalogue, seeds, store (Riverpod notifiers), weather
  features/   one folder per area; screens and their private widgets
test/
```

Rules that keep it simple:

- `domain/` imports nothing from `data/`, `core/ui` or `features/`. It may import `core/scenery/scene_spec.dart`.
- Features never import other features. They navigate with `Routes` and share state through providers.
- UI imports `package:material_ui/material_ui.dart`. `package:flutter/material.dart` is deprecated.
- State is Riverpod 3 `Notifier`s. Models are immutable with `copyWith`, `toJson`, `fromJson`.
- Time comes from `clockProvider`, never `DateTime.now()` directly, so tests and demos are repeatable.

## Roles

| Role | Milestone cap | What they do |
| --- | --- | --- |
| Explorer | orange | New user. Browses, takes the quiz and lessons, completes four Trail-ready steps to become a member |
| Member | yellow | Books, packs, trains, tracks live, raises SOS, posts, collects stamps |
| Trek leader | green | Roster, QR check-in, health rounds, headcounts, briefings, batch incidents |
| Organiser | blue | Treks, batches, bookings, leader assignment, payouts |
| Admin | black | Approvals, safety desk, people, moderation, broadcasts, controls, audit |

`RolePolicy` is the single source of truth. Screens use it to decide what to show, and every store mutation calls `guard.require(permission)` before it changes anything.

## Store

`PersistedNotifier<T>` loads JSON from `JsonStore` on build and writes back on change. `JsonStore` is backed by `shared_preferences` in the app and by a map in tests. Swapping in a backend means replacing these notifiers' load and save, not the screens.
