#!/usr/bin/env bash
# Tries every page of the app on the newest iPhone simulator there is. Wipes what
# the app has saved there. `.github/workflows/phone.yml` runs it.
set -euo pipefail
cd "$(dirname "$0")/.."

app=com.trekperience.trekperience build=build/ios/iphonesimulator/Runner.app
phone=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
found = [d for os, all in sorted(json.load(sys.stdin)["devices"].items())
         if "iOS" in os for d in all if d["name"].startswith("iPhone")]
print(found[-1]["udid"])
print(found[-1]["name"], file=sys.stderr)')
flutter build ios --simulator --debug -t integration_test/phone_test.dart --dart-define=WALKS=true

xcrun simctl boot "$phone" || true
xcrun simctl bootstatus "$phone" -b
xcrun simctl install "$phone" "$build"
for what in location camera photos motion; do xcrun simctl privacy "$phone" grant $what $app; done
# Somebody walks up towards Triund with it.
xcrun simctl location "$phone" start --speed=2.5 --interval=1 32.2457,76.3327 32.2907,76.3327

mkdir -p build/phone
if ! flutter drive -d "$phone" --driver test_driver/phone.dart --use-application-binary "$build" \
  2>&1 | tee build/phone/drive.log; then
  text=$(tail -n 40 build/phone/drive.log | tail -c 3800)
  text=${text//'%'/%25}; text=${text//$'\r'/}
  echo "::error title=The end of the log::${text//$'\n'/%0A}"
  exit 1
fi
