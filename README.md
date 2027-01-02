# Trekperience

India, one milestone at a time. A trekking app for Android and iOS, built with Flutter.

29 real treks from Kashmir to the Andamans, and everything around the walk: choosing, booking, packing, training, tracking, getting help, and the stories afterwards. Five roles share one app and one store, so what an organiser opens, a member can book, a leader checks in and an admin keeps an eye on.

![Three phones showing the opening, the map, a trek, the boarding pass, a walk and the passport stamp](docs/screens/tour.webp)

Every landscape is painted by the app itself, with its own land, trees, season and hour of the day. There is not one photograph in it, and nothing moves for somebody who has asked their phone for less motion.

## What is in it

**Choosing.** A road lined with milestones, one for each trek, that folds up into a map of India. A dial that turns through the year. A search that forgives slips and knows other names. Six questions that end in three treks. Two treks side by side. The long weekends of the year ahead, with the treks that fit into each.

**Knowing.** Each trek has its stages, a height profile to run a finger along, a sketch of the route to walk from stop to stop, the weather hour by hour, permits, costs, who should not go, and whether it is open, with the source and the day it was checked.

**Booking.** Dates, people, hired gear, somebody to carry the bag, a fare that adds up in front of you, a boarding pass that turns over, a room for the batch, a shared bill.

**Getting ready.** A packing list that weighs the bag, a training plan, lessons on altitude, weather and leaving nothing behind, reminders that come without a connection, and your plan sent to somebody at home with the hour at which to worry.

**Walking.** GPS tracking that goes on with the screen off for as long as the app stays open in the background, distance, climb and pace, a compass, a lantern, an altitude check, the real stars over tonight's camp, and SOS: hold for three seconds, real numbers at hand, signed in or not.

**Coming home.** A stamp in the passport, a journal, certificates, a level that grows with the walks, and a campfire for stories, tips and company for the next one.

**Working.** Roster, scanner, health rounds, headcounts and briefings for leaders. Batches, trek studio, bookings and payouts for organisers. Approvals, safety desk, people, moderation, broadcasts, switches and an audit for admins.

## Try it

```bash
flutter pub get
```

```bash
flutter run
```

Made with Flutter 3.50.4. Without a phone, `flutter run -d chrome` shows nearly everything; GPS, camera, torch and sensors need a device.

Every push also builds an Android APK. Open the latest run under **Actions → Build** and download `trekperience-android`. A newer one installs over the last. If the phone refuses it, GitHub has had to make a new signing key (it forgets the old one after a week without a build), and the app has to be removed first.

On the sign-in page, **Look around as** opens the app as one of these people. You → Switch account changes who you are at any time.

| | Role | What to look at |
| --- | --- | --- |
| Ishaan | Explorer, signed up today | The quiz, lessons, four steps to become trail-ready |
| Ananya | Member with a trip next week | Boarding pass, packing, a simulated walk, passport, campfire |
| Stanzin | Trek leader, out today with a batch | Roster, scanner, health round, headcount, briefing |
| Meera | Organiser | Batches, leaders, trek studio, bookings, payouts |
| Kabir | Admin | Approvals, safety desk, people, moderation, broadcast |

The demo world is built around the day you open it, so somebody is always out on the trail today.

![The home page of an explorer, a member, a leader, an organiser and an admin](docs/screens/roles.webp)

## What is real and what is a demo

- **Real:** the treks and their facts, seasons, access notes, permits, helplines and lessons, each with its sources and the day they were checked (1 January 2027). Weather comes live from Open-Meteo; without a connection the app shows its last copy, then a typical day for the season that says so. Tracking, compass, torch, reminders and the codes on the passes are the phone's own.
- **Demo:** there is no server. Sign-in codes, payments and uploads say so where they happen. Everybody you meet in the app is made up, and an SOS raised here reaches the other roles on the same phone, not a rescue team. The app always shows the real emergency numbers beside it.

## Before you release it

1. **Walk with it.** So far it has run on an Android emulator and an iPhone simulator, never on a phone in somebody's hand. Try an hour of GPS with the screen off, the scanner, the reminders, the torch, and a screen reader (TalkBack, VoiceOver).
2. **Ring every helpline**, and again before each season. Start with the ones that could not be confirmed a second time: the district lines of Uttarakhand other than Uttarkashi and Pithoragarh, the Himachal state landline, Kullu, the landlines of Maharashtra, Karnataka, Kerala and Meghalaya, the Andaman control room and hospital, 1554, 1363 and 1800-11-1363.
3. **Check the access notes again.** On 1 January 2027 three treks were closed and five restricted. The status of Harihar, Meesapulimala and Saddle Peak could not be confirmed a second time. The avalanche alert at Brahmatal ran to 30 December 2026; as long as a note speaks of avalanches the app warns of them from December to March, so reword it once that is over.
4. **Put in your own hire list.** Comfort ratings, weights and rents of the sleeping bags are sample values. People sleep above 4,000 m by them.
5. **Have the star stories read** by somebody who knows them. The names and stories of the nakshatras were put together from summaries.
6. **Put a server behind the store.** Each notifier in `lib/data/store` loads and saves in one place; the rules and permissions then belong on the server as well.
7. **Compare the public holidays** in `lib/data/catalog/holidays_data.dart` with the order of the Department of Personnel and Training. They were taken from sites that reprint it. Eid, Bakrid, Muharram and Milad follow the moon and can move by a day. Each summer, add the list of the year to come.
8. **Read Open-Meteo's terms.** The free service is for non-commercial use.
9. **Sign it with your own keys**, and choose the final application id before the first upload.
10. **Prepare what the stores ask for:** a privacy policy (on an iPhone, health answers are part of the phone's own backup, see docs/ARCHITECTURE.md), Google Play's declaration for a location service that runs in the foreground (with a short video), and the privacy forms of both stores. Location, health answers, contacts and photos belong in them, and so do the usage figures that the barcode reader, Google ML Kit, reports to Google.

## How it is put together

`lib/domain` holds the rules, `lib/data` the store and the catalogue, `lib/features` the screens, `lib/core` the movement, scenery and parts they are made of. The `web` folder is there for quick looks in a browser; the app is meant for phones.

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): where code goes and why
- [docs/DESIGN.md](docs/DESIGN.md): how it should look, move and speak
- [docs/DATA.md](docs/DATA.md): the store, the models, weather and live tracking

Rules, store, every page for every role, and whole journeys from sign-in to certificate:

```bash
flutter test
```

One picture of every screen, in `build/shots`:

```bash
flutter test test/shots/app_shot.dart
```

Every page on a real phone or an emulator, with its GPS, its reminders and the live forecast. It wipes what the app has saved there. GitHub runs it on both systems under **Actions → On a phone**:

```bash
flutter drive --driver test_driver/phone.dart --target integration_test/phone_test.dart
```

The catalogue, after a change in `tool/catalog`:

```bash
dart run tool/build_catalog.dart && dart format lib/data/catalog
```

## Credits

- Lettering: [Anek](https://github.com/EkType/Anek) by Ek Type, SIL Open Font License
- Icons: Material Icons by Google, Apache License 2.0
- Map of India: `@svg-maps/india` by Victor Cazanave, CC BY 4.0, simplified
- Heights above the sea: Earth Gravitational Model 1996 by NASA and NIMA, public domain
- Position: [geolocator](https://pub.dev/packages/geolocator) by Baseflow, MIT License, its Android part with two small additions in `third_party`
- Stars: [d3-celestial](https://github.com/ofrohn/d3-celestial) by Olaf Frohn, BSD 3-Clause
- Weather: [Open-Meteo](https://open-meteo.com), CC BY 4.0
- Route sketches follow points from OpenStreetMap, © OpenStreetMap contributors, ODbL

The sources of each trek are on its page in the app and in `tool/catalog/treks`.
