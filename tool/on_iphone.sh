#!/usr/bin/env bash
# Tries every page of the app on the newest iPhone simulator there is. Wipes what
# the app has saved there. `.github/workflows/phone.yml` runs it.
set -euo pipefail
cd "$(dirname "$0")/.."

app=com.trekperience.trekperience build=build/ios/iphonesimulator/Runner.app
log=build/phone/drive.log
phone=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
found = [d for os, all in sorted(json.load(sys.stdin)["devices"].items())
         if "iOS" in os for d in all if d["name"].startswith("iPhone")]
print(found[-1]["udid"])
print(found[-1]["name"], file=sys.stderr)')
flutter build ios --simulator --debug -t integration_test/phone_test.dart --dart-define=WALKS=true
mkdir -p build/phone

# The end of the log also stands on the page of the run.
tell() { # warning or error, and a title
  local text; text=$(tail -n 40 "$log" | tail -c 3800)
  text=${text//'%'/%25}; text=${text//$'\r'/}
  echo "::$1 title=$2::${text//$'\n'/%0A}"
}

start() {
  xcrun simctl boot "$phone" || true
  xcrun simctl bootstatus "$phone" -b
  xcrun simctl install "$phone" "$build"
  for what in location camera photos motion; do xcrun simctl privacy "$phone" grant $what $app; done
  # Somebody walks up towards Triund with it.
  xcrun simctl location "$phone" start --speed=2.5 --interval=1 32.2457,76.3327 32.2907,76.3327
}

# A quarter of an hour is usual. Says 124 when it has to be given up.
drive() {
  flutter drive -d "$phone" --driver test_driver/phone.dart --use-application-binary "$build" \
    > >(tee "$log") 2>&1 &
  local it=$! end=$((SECONDS + 1500))
  while kill -0 $it 2> /dev/null; do
    if ((SECONDS > end)); then
      kill $it
      return 124
    fi
    sleep 2
  done
  wait $it
}

start
result=0; drive || result=$?
if ((result == 124)); then
  # A simulator sometimes stops answering. Then it gets one more chance.
  tell warning 'It stopped answering'
  xcrun simctl shutdown "$phone"
  start
  result=0; drive || result=$?
fi
if ((result)); then tell error 'The end of the log'; fi
exit $result
