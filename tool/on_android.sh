#!/usr/bin/env bash
# Tries the app on an Android emulator that is running. Wipes what the app has
# saved there. `.github/workflows/phone.yml` builds the app and runs this.
#
#   tool/on_android.sh pages <debug.apk>      every page, for everybody
#   tool/on_android.sh shipped <release.apk>  the release build, as it would ship
set -uo pipefail
cd "$(dirname "$0")/.."

what=${1:-} apk=${2:-} app=com.trekperience.trekperience
if [[ ! $what =~ ^(pages|shipped)$ || ! -f $apk ]]; then sed -n '2,6p' "$0"; exit 2; fi
mkdir -p build/phone
failed=0

# An emulator sometimes stops answering. Nothing here may wait for it for ever.
within() { # seconds, and a command
  if command -v timeout > /dev/null; then timeout -k 20 "$1" "${@:2}"; else command "${@:2}"; fi
}
adb() { within 60 adb "$@"; }

# A phone of the usual size, whatever the number of its pixels.
screen() { adb shell wm size "$1"; adb shell wm density "$2"; }

# With everything allowed that it will ask for.
install() { within 600 adb install -g "$apk" > /dev/null; }

# On GitHub it also stands on the page of the run.
tell() { # notice or error, title; the text comes in
  local text; text=$(tail -n 40 | tail -c 3800)
  if [[ -z ${GITHUB_ACTIONS:-} ]]; then printf '%s: %s\n%s\n\n' "$1" "$2" "$text"; return; fi
  text=${text//'%'/%25}; text=${text//$'\r'/}; text=${text//$'\n'/%0A}
  printf '::%s title=%s::%s\n' "$1" "$2" "$text"
}

# Every page of the debug build, and what only a phone can answer.
pages() {
  local log=build/phone/drive.log lines=0 heard drive
  screen 540x1170 240
  install
  : > "$log"
  within 3000 flutter drive --driver test_driver/phone.dart --use-application-binary "$apk" \
    > >(tee "$log") 2>&1 &
  drive=$! heard=$SECONDS
  # It has something to say on every page. Once it falls silent it has got stuck,
  # and only then can be seen on what.
  while kill -0 $drive 2> /dev/null; do
    sleep 5
    if (($(wc -l < "$log") > lines)); then lines=$(wc -l < "$log") heard=$SECONDS; fi
    if ((SECONDS - heard > 180)); then
      waits_for | tell error 'It stands still'
      pkill -P $drive
      break
    fi
  done
  if ! wait $drive; then
    failed=1
    tell error 'The end of the log' < "$log"
  fi
}

# What the threads that draw are waiting for, or that nobody answers any more.
waits_for() {
  local pid; pid=$(adb shell pidof -s "$app" | tr -d '\r')
  if [[ -z $pid ]]; then echo 'The emulator does not answer, or the app is gone'; return; fi
  adb shell su 0 debuggerd -b "$pid" | tr -d '\r' | sed -E 's/ \(BuildId[^)]*\)//; s/ pc 0*/ /; s#/[^ ]*/##' |
    awk -v RS= -v pid="$pid" '$0 ~ "1[.](ui|raster|io)|sysTid=" pid "\n" {
      n = split($0, line, "\n"); for (i = 1; i <= n && i < 11; i++) print line[i] }'
}

said() { adb logcat -d -s flutter:I | grep -o 'SHIPPED .*'; }
wait_for() { # a word, seconds
  local end=$((SECONDS + $2))
  until said | grep "$1" > /dev/null; do
    if ! adb get-state > /dev/null 2>&1; then echo 'The emulator is gone'; return 1; fi
    if ((SECONDS > end)); then echo "Waited $2 s for it to say $1"; return 1; fi
    sleep 1
  done
}
open() { adb shell am start -W -n "$app/.MainActivity" "$@" | grep TotalTime; }

# What Android noted from the app itself, or about it if it is gone.
noted() {
  local pid; pid=$(adb shell pidof -s "$app" | tr -d '\r')
  adb shell dumpsys window | grep -m 1 mCurrentFocus
  if [[ -n $pid ]]; then
    echo "It runs as $pid"
    adb logcat -d -v brief --pid="$pid"
  else
    echo 'It does not run any more'
    adb logcat -d -v brief | grep -i "flutter\|$app\|lowmemory"
  fi
}

# Put away for a moment and taken out again. What the app keeps as pictures has
# to look as it did.
away() {
  local before=build/phone/before.raw after=build/phone/after.raw
  adb exec-out screencap > "$before"
  adb shell input keyevent HOME
  sleep 4
  open > /dev/null
  sleep 4
  adb exec-out screencap > "$after"
  echo "Put away and taken out again, $((100 * $(cmp -l "$before" "$after" | wc -l) /
    $(wc -c < "$before")))% of the picture is different"
}

# Whether the build that throws away what seems unused still does everything.
shipped() {
  local log=build/phone/release.log
  # It draws as on a real phone, and the processor has to stand in for the
  # graphics card. So few pixels, and none that move.
  screen 360x780 160
  adb shell settings put global transition_animation_scale 0
  install
  {
    open
    if wait_for walking 400; then
      adb exec-out screencap -p > build/phone/release.png
      echo "Its notice while walking: $(adb shell dumpsys activity services "$app" | grep -o 'isForeground=true' | head -n 1)"
      wait_for done 240 && away
    fi
    said
    noted > build/phone/first.txt
    echo "Alarms: $(adb shell dumpsys alarm | grep -c "tag=.*$app")"
    echo "Shortcuts: $(adb shell dumpsys shortcut | grep -A 400 "Package: $app" | grep -o 'shortLabel=[^,]*' | sort -u | tr '\n' ' ')"

    # Swept away, and opened again with the first of them.
    adb shell am force-stop "$app"
    adb logcat -c
    open -a android.intent.action.RUN --es "'some unique action key'" /sos
    wait_for done 180
    said
    noted > build/phone/second.txt
  } > "$log"
  if grep -q 'FAILED\|Waited\|gone' "$log" ||
    ! grep -q 'isForeground=true' "$log" ||
    ! grep -q 'SHIPPED opened /sos for u-ananya' "$log"; then
    failed=1
    tell error 'The release build' < "$log"
    head -n 30 build/phone/first.txt | tell error 'The beginning of its first log'
    tell error 'The end of its first log' < build/phone/first.txt
    tell error 'The end of its second log' < build/phone/second.txt
  else
    tell notice 'The release build' < "$log"
  fi
}

# Somebody walks up towards Triund and back with it. Satellites count from the
# ellipsoid: their 1,800 m are 1,840 m above the sea there.
adb shell svc power stayon true
adb shell settings put secure location_mode 3
walk() {
  for ((i = 0; ; i++)); do
    adb emu geo fix 76.3327 "$(awk -v i=$i 'BEGIN { i %= 1200; if (i > 600) i = 1200 - i
      printf "%.6f", 32.2457 + i * 0.0000225 }')" 1800
    sleep 1
  done
}
walk > /dev/null 2>&1 & walker=$!
trap 'kill $walker' EXIT

adb logcat -c
"$what"

crashes=$(adb logcat -b crash -d | grep -A 30 "$app")
if [[ -n $crashes ]]; then
  failed=1
  tell error 'It crashed' <<< "$crashes"
fi
exit $failed
