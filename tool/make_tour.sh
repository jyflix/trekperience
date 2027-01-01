#!/usr/bin/env bash
# Puts the clips of test/shots/film_shot.dart together as the moving picture at
# the top of the README: three phones, side by side.
#
#   flutter test test/shots/film_shot.dart && tool/make_tour.sh
#
# Needs ffmpeg with libwebp.
set -euo pipefail
cd "$(dirname "$0")/.."

film=build/film
out=docs/screens/tour.webp
fps=${FPS:-15} width=${WIDTH:-300} gap=24 quality=${QUALITY:-62}
height=$((width * 844 / 390 / 2 * 2))

# A phone is a list of clips: name, where to start and how long, in seconds.
phone1='opening 0.3 3.8  map 0 2.9  trek 0 5.0'
phone2='packing 0 2.5  pass 0 4.1  walk 0 2.1  stamp 0 3.0'
phone3='arrival 0.2 2.9  approve 0 3.6  fire 0 2.4  sky 0.1 2.8'

inputs=() graph='' n=0
for p in 1 2 3; do
  clips=phone$p; set -- ${!clips}; row='' count=0
  while (($#)); do
    inputs+=(-ss "$2" -t "$3" -i "$film/$1.mp4")
    row+="[$n:v]"; n=$((n + 1)); count=$((count + 1)); shift 3
  done
  graph+="${row}concat=n=$count:v=1,fps=$fps,scale=$width:$height:flags=lanczos,format=yuva444p[p$p];"
done
inputs+=(-loop 1 -t 12.2 -i "$film/mask.png")
inputs+=(-loop 1 -t 12.2 -i "$film/edge.png")
graph+="[$n:v]scale=$width:$height,format=gray,split=3[m1][m2][m3];"
graph+="[$((n + 1)):v]scale=$width:$height,format=rgba,split=3[e1][e2][e3];"
for p in 1 2 3; do
  graph+="[p$p][m$p]alphamerge=shortest=1[a$p];[a$p][e$p]overlay=format=auto:shortest=1"
  ((p < 3)) && graph+=",pad=$((width + gap)):$height:0:0:color=black@0"
  graph+="[q$p];"
done
graph+="[q1][q2][q3]hstack=inputs=3:shortest=1"

# The rounded glass, and a thin edge that shows it on a white page.
from='hypot(max(0\,abs(X-389.5)-(389.5-88))\,max(0\,abs(Y-843.5)-(843.5-88)))'
ffmpeg -y -loglevel error -f lavfi -i "color=black:s=780x1688,format=gray,geq=lum='255*lte($from\,88)'" \
  -frames:v 1 "$film/mask.png"
ffmpeg -y -loglevel error -f lavfi -i "color=black:s=780x1688,format=rgba,geq=r=110:g=125:b=135:a='110*between($from\,84.5\,88)'" \
  -frames:v 1 "$film/edge.png"
mkdir -p "$(dirname "$out")"
ffmpeg -y -loglevel error "${inputs[@]}" -filter_complex "$graph" \
  -c:v libwebp_anim -quality "$quality" -compression_level 4 -loop 0 -an "$out"
ls -la "$out"
