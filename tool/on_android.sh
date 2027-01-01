#!/usr/bin/env bash
# Tries the app on an Android emulator that is running: every page of the debug
# build, then the release build as it would ship. Wipes what the app has saved
# there. `.github/workflows/phone.yml` builds the two and runs this.
#
#   tool/on_android.sh <debug.apk> <release.apk>
set -uo pipefail
cd "$(dirname "$0")/.."

debug=$1 release=$2 app=com.trekperience.trekperience
mkdir -p build/phone
failed=0

# On GitHub it also stands on the page of the run.
tell() { # notice or error, title; the text comes in
  local text; text=$(tail -n 40 | tail -c 3800)
  if [[ -z ${GITHUB_ACTIONS:-} ]]; then printf '%s: %s\n%s\n\n' "$1" "$2" "$text"; return; fi
  text=${text//'%'/%25}; text=${text//$'\r'/}; text=${text//$'\n'/%0A}
  printf '::%s title=%s::%s\n' "$1" "$2" "$text"
}

# A phone of the usual size, and somebody who walks up to Triund and back with it.
adb shell wm size 720x1560
adb shell wm density 320
adb shell svc power stayon true
adb shell settings put secure location_mode 3
walk() {
  for ((i = 0; ; i++)); do
    adb emu geo fix 76.3327 "$(awk -v i=$i 'BEGIN { i %= 1200; if (i > 600) i = 1200 - i
      printf "%.6f", 32.2457 + i * 0.0000225 }')" 1800 > /dev/null 2>&1
    sleep 1
  done
}
walk & walker=$!
trap 'kill $walker' EXIT

adb logcat -c
# Installed here first, with everything allowed that it will ask for.
adb install -g "$debug" > /dev/null
if ! flutter drive --driver test_driver/phone.dart --use-application-binary "$debug" \
  2>&1 | tee build/phone/drive.log; then
  failed=1
  tell error 'The end of the log' < build/phone/drive.log
fi

adb uninstall "$app" > /dev/null
adb install -g "$release" > /dev/null
said() { adb logcat -d -s flutter:I | grep -o 'SHIPPED .*'; }
wait_for() { # a word, seconds
  for ((n = 0; n < $2; n++)); do said | grep -q "$1" && return; sleep 1; done
  echo "Waited $2 s for it to say $1"
}
open() { adb shell am start -W -n "$app/.MainActivity" "$@" | grep TotalTime; }
{
  adb logcat -c
  open
  wait_for walking 240
  adb exec-out screencap -p > build/phone/release.png
  echo "Its notice while walking: $(adb shell dumpsys activity services "$app" | grep -o 'isForeground=true' | head -n 1)"
  wait_for done 90
  said
  echo "Alarms: $(adb shell dumpsys alarm | grep -c "tag=.*$app")"
  echo "Shortcuts: $(adb shell dumpsys shortcut | grep -A 400 "Package: $app" | grep -o 'shortLabel=[^,]*' | sort -u | tr '\n' ' ')"

  # Swept away, and opened again with the first of them.
  adb shell am force-stop "$app"
  adb logcat -c
  open -a android.intent.action.RUN --es "'some unique action key'" /sos
  wait_for done 60
  said
} > build/phone/release.log
if grep -q 'FAILED\|Waited' build/phone/release.log ||
  ! grep -q 'isForeground=true' build/phone/release.log ||
  ! grep -q 'SHIPPED opened /sos for u-ananya' build/phone/release.log; then
  failed=1
  tell error 'The release build' < build/phone/release.log
else
  tell notice 'The release build' < build/phone/release.log
fi

crashes=$(adb logcat -b crash -d | grep -A 30 "$app")
if [[ -n $crashes ]]; then
  failed=1
  tell error 'It crashed' <<< "$crashes"
fi
exit $failed
