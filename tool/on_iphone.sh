#!/usr/bin/env bash
# Tries the app on the newest iPhone simulator there is: whether it comes up every
# time, and then every page. Wipes what the app has saved there.
# `.github/workflows/phone.yml` runs it.
set -euo pipefail
cd "$(dirname "$0")/.."

app=com.trekperience.trekperience build=build/ios/iphonesimulator/Runner.app
log=build/phone/drive.log said=build/phone/app.log door=50300
phone=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
found = [d for os, all in sorted(json.load(sys.stdin)["devices"].items())
         if "iOS" in os for d in all if d["name"].startswith("iPhone")]
print(found[-1]["udid"])
print(found[-1]["name"], file=sys.stderr)')
flutter build ios --simulator --debug -t integration_test/phone_test.dart --dart-define=WALKS=true
mkdir -p build/phone

# It also stands on the page of the run.
tell() { # notice, warning or error, and a title; the text comes in
  local text; text=$(tail -n 40 | tail -c 3800)
  text=${text//'%'/%25}; text=${text//$'\r'/}
  echo "::$1 title=$2::${text//$'\n'/%0A}"
}

# A simulator sometimes stops answering. Nothing here may wait for it for ever.
within() { # seconds, and a command; 124 when it had to be given up
  local end=$((SECONDS + $1)) it
  "${@:2}" & it=$!
  while kill -0 $it 2> /dev/null; do
    if ((SECONDS > end)); then
      kill $it
      echo "Gave up after $1 s: ${*:2:3}"
      return 124
    fi
    sleep .2
  done
  wait $it
}

# Gives the app to a phone that has just been switched on.
start() {
  within 60 xcrun simctl boot "$phone"
  within 600 xcrun simctl bootstatus "$phone" -b | tail -n 3 || return 124
  within 120 xcrun simctl install "$phone" "$build" || return 124
  for what in location camera photos motion; do
    within 30 xcrun simctl privacy "$phone" grant $what $app || return 124
  done
  # Somebody walks up towards Triund with it.
  within 30 xcrun simctl location "$phone" start --speed=2.5 --interval=1 \
    32.2457,76.3327 32.2907,76.3327
}

# Opens the app as a tap on its icon would, and waits until it answers.
# `flutter drive` would look for it in the log of the simulator, and wait for ever
# once the app has spoken before the log was read. So it gets a door that is known.
comes_up() {
  local since=$SECONDS
  within 60 xcrun simctl terminate "$phone" $app 2> /dev/null # Not the first time
  closed="$closed $((SECONDS - since))" since=$SECONDS
  door=$((door + 1))
  within 60 xcrun simctl launch "$phone" $app --vm-service-port=$door \
    --disable-service-auth-codes --enable-dart-profiling --enable-checked-mode \
    --verify-entry-points || return 124
  until curl --silent --output /dev/null --max-time 2 "http://127.0.0.1:$door/"; do
    if ((SECONDS - since > 120)); then echo 'It is open, but does not answer'; return 124; fi
    sleep .2
  done
  opened="$opened $((SECONDS - since))"
}

# What can be seen from outside of an app that does not answer.
looks_like() {
  within 30 xcrun simctl io "$phone" screenshot build/phone/silent.png
  within 30 xcrun simctl spawn "$phone" launchctl list | grep $app || echo 'It does not run'
  within 30 sample Runner 1 -mayDie | grep -A 16 main-thread | cut -c 1-140
  tail -n 12 "$said"
}

pages() {
  local closed='' opened='' listener result=0
  start || return 124
  xcrun simctl spawn "$phone" log stream --style compact \
    --predicate 'processImagePath ENDSWITH "/Runner" AND senderImagePath ENDSWITH "/Flutter"' \
    > "$said" 2>&1 < /dev/null & listener=$!
  # One that comes up only now and then would be worse than one that never does.
  for _ in 1 2 3 4 5; do comes_up || { result=$?; break; }; done
  if ((result == 0)); then
    echo "It came up after$opened s. Closing it took$closed s" | tell notice 'Five starts'
    VM_SERVICE_URL=http://127.0.0.1:$door/ within 1500 dart test_driver/phone.dart || result=$?
  fi
  if ((result == 124)); then looks_like; fi
  kill $listener 2> /dev/null
  return $result
}

result=0
pages 2>&1 | tee "$log" || result=$?
if ((result == 124)); then
  tell warning 'It stopped answering' < "$log"
  within 120 xcrun simctl shutdown "$phone" || true
  result=0
  pages 2>&1 | tee "$log" || result=$?
fi
if ((result)); then tell error 'The end of the log' < "$log"; fi
exit $result
