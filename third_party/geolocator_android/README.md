# geolocator_android 5.3.1, with one value added

This is the Android part of [geolocator](https://pub.dev/packages/geolocator) by Baseflow, MIT License, as it is on pub.dev, without its example and tests. `dependency_overrides` in the app's `pubspec.yaml` puts it in place of the original.

What is different is marked with `Trekperience:` in two files:

- `LocationMapper.java` also hands over the height above the ellipsoid, as the satellites gave it.
- `android_position.dart` passes it on as `AndroidPosition.ellipsoidAltitude`.

**Why.** The original has one height, and it can be measured from the ellipsoid or from the sea without saying which. Across India that is 20 to 100 m apart. It can count from the sea with `useMSLAltitude`, but then it listens to the satellite receiver's raw sentences, and starting and stopping that holds up the whole app until Android answers. On an emulator Android sometimes never did, and the app stood still for good. So the app leaves `useMSLAltitude` off and takes the sea off by itself, in `lib/data/live/sea_level.dart`.

**For a newer version.** Copy it over this one, leave out `example` and `test`, and make the two changes again. Without them the app does not build, so they cannot be forgotten. Once the original says which height it gives, this folder and the override can go.
