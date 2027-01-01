#!/usr/bin/env bash
# Only for the experiment in try.yml: looks at a run that stands still, from the
# outside. Goes again.
log=build/phone/drive.log out=build/outside
mkdir -p $out build/phone
export PATH="$ANDROID_HOME/platform-tools:$PATH"
app=com.trekperience.trekperience
until [ -f $log ]; do sleep 2; done
last=0 heard=$(date +%s)
while true; do
  sleep 5
  n=$(wc -l < $log) now=$(date +%s)
  if [ "$COPY" = 'as it was' ] || [ "$COPY" = 'looked at' ]; then
    timeout 15 adb shell dumpsys location 2>&1 | tr -d '\r' > $out/location.txt
    grep -i 'nmea' $out/location.txt | sed -E 's/[0-9]{2}-[0-9]{2} [0-9:.]+//; s/@[0-9a-f]+//; s/[0-9]{4,}//g' | cut -c1-150 >> $out/nmea.txt
    grep -i -A4 'nmea provider' $out/location.txt | grep -i 'trekperience\|service:\|registered' | cut -c1-150 >> $out/nmea.txt
  fi
  if [ "$n" -gt "$last" ]; then last=$n heard=$now; fi
  if [ $((now - heard)) -gt 100 ]; then
    qemu=$(pgrep -f qemu-system | head -1)
    timeout 90 sudo gdb -p "$qemu" -batch -ex 'thread apply all bt 14' > $out/gdb.txt 2>&1
    pid=$(timeout 20 adb shell pidof -s $app | tr -d '\r')
    {
      echo "Silent after $(grep -o '[0-9]* s: .*' $log | tail -1), page $(grep -c ' s: ' $log) in all, at $(date +%T)"
      echo "emulator: ${qemu:-gone}, $(timeout 20 adb get-state 2>&1), $(timeout 20 adb shell uptime 2>&1 | cut -c1-90)"
      echo "the app: ${pid:-gone}"
      free -m | sed -n 2p
      echo 'busiest threads of the emulator:'
      top -H -b -n 2 -d 3 -p "$qemu" | awk '/PID/ { k++ } k == 2' | head -14 | awk '{ print "  " $1, $8, $9, $12, $13 }'
      echo 'busiest in the phone:'
      timeout 30 adb shell top -H -b -n 1 -m 8 | tail -n 9 | cut -c1-110
    } > $out/outside.txt 2>&1
    timeout 60 adb shell su 0 debuggerd -b "$pid" > $out/app.txt 2>&1
    timeout 60 adb shell su 0 debuggerd -b "$(timeout 20 adb shell pidof -s surfaceflinger | tr -d '\r')" > $out/flinger.txt 2>&1
    timeout 20 adb exec-out screencap -p > $out/screen.png
    echo "a picture of the screen: $(wc -c < $out/screen.png) bytes" >> $out/outside.txt
    before=$(wc -l < $log)
    timeout 20 adb shell input tap 270 900
    sleep 12
    echo "twelve seconds after a touch: $(($(wc -l < $log) - before)) more lines" >> $out/outside.txt
    tail -n 5 $log | cut -c1-160 >> $out/outside.txt
    timeout 20 adb logcat -d -t 400 | grep -i 'anr\|watchdog\|impeller\|flutter\|surfaceflinger\|emugl\|gralloc\|hwc' | tail -n 30 | cut -c1-200 > $out/logcat.txt
    sudo dmesg | tail -n 5 | cut -c1-200 >> $out/outside.txt
    exit
  fi
done
