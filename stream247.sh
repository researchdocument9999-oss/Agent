#!/usr/bin/env bash
# Loop channel videos to YouTube Live on 3 stream keys.
# Keys come from Codespaces secrets YT_KEY_NATURAL, YT_KEY_OM, YT_KEY_FLUTE (never printed).
# Each start: refresh the channel list (new uploads included), pick the next 6 videos
# in rotation, give each stream 2 videos that play one after another forever.
set -u
cd "$(dirname "$0")"
mkdir -p live && cd live
CH="https://www.youtube.com/channel/UCg3njMSDIQXS5akLegKj6Qw/videos"
command -v ffmpeg >/dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg)
pip install -q -U "yt-dlp[default]"
pkill -f "rtmp://a.rtmp.youtube.com" 2>/dev/null; sleep 2
yt-dlp --flat-playlist --print "%(id)s" "$CH" > list.txt   # newest first
N=$(wc -l < list.txt); echo "Videos found: $N"
[ "$N" -eq 0 ] && { echo "no videos"; echo DONE; exit 1; }
OFF=$(cat offset.txt 2>/dev/null || echo 0)
PER=2; KEYS=(YT_KEY_NATURAL YT_KEY_OM YT_KEY_FLUTE)
pick() { sed -n "$(( ($1 % N) + 1 ))p" list.txt; }
get() { [ -f "$1.mp4" ] || yt-dlp -q -f "bv*[vcodec^=avc1][height<=720]+ba[ext=m4a]/b[ext=mp4]" \
      --merge-output-format mp4 -o "$1.mp4" "https://www.youtube.com/watch?v=$1"; [ -f "$1.mp4" ]; }
ls *.mp4 2>/dev/null | head -n -12 | xargs -r rm -f   # keep disk small
for s in 0 1 2; do
  var=${KEYS[$s]}; key="${!var:-}"
  [ -z "$key" ] && { echo "stream $((s+1)): secret $var missing"; continue; }
  files=""
  for j in $(seq 0 $((PER-1))); do
    id=$(pick $(( OFF + s*PER + j ))); get "$id" && files="$files $id.mp4" || echo "download failed $id"
  done
  [ -z "$files" ] && { echo "stream $((s+1)): no video"; continue; }
  nohup bash -c "while true; do for f in $files; do ffmpeg -hide_banner -loglevel error -re -i \$f \
      -c copy -f flv 'rtmp://a.rtmp.youtube.com/live2/$key'; sleep 2; done; done" > "s$s.log" 2>&1 &
  echo "stream $((s+1)) ($var): LIVE with$files"
done
echo $(( OFF + 3*PER )) > offset.txt
echo DONE
