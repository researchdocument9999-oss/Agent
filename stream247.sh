#!/usr/bin/env bash
# Loop channel videos to YouTube Live. Keys come from Codespaces secrets
# YT_KEY_NATURAL, YT_KEY_OM, YT_KEY_FLUTE (never printed).
set -u
cd "$(dirname "$0")"
mkdir -p live && cd live
CH="https://www.youtube.com/channel/UCg3njMSDIQXS5akLegKj6Qw/videos"
command -v ffmpeg >/dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg)
pip install -q -U "yt-dlp[default]"
yt-dlp --flat-playlist --print "%(id)s|%(title)s" "$CH" > list.txt
echo "Videos found: $(wc -l < list.txt)"

start() { # name pattern keyvar
  local name="$1" pat="$2" key="${!3:-}"
  [ -z "$key" ] && { echo "$name: secret $3 missing"; return; }
  local id; id=$(grep -i "$pat" list.txt | tail -1 | cut -d'|' -f1)
  [ -z "$id" ] && { echo "$name: no video matching '$pat'"; return; }
  [ -f "$name.mp4" ] || yt-dlp -q -f "bv*[vcodec^=avc1][height<=720]+ba[ext=m4a]/b[ext=mp4]" \
      --merge-output-format mp4 -o "$name.mp4" "https://www.youtube.com/watch?v=$id"
  [ -f "$name.mp4" ] || { echo "$name: download failed"; return; }
  nohup bash -c "while true; do ffmpeg -hide_banner -loglevel error -re -stream_loop -1 -i '$name.mp4' \
      -c copy -f flv 'rtmp://a.rtmp.youtube.com/live2/$key'; sleep 5; done" > "$name.log" 2>&1 &
  echo "$name: LIVE loop started (video $id)"
}
start natural "Natural Relaxing" YT_KEY_NATURAL
start om "Om Music" YT_KEY_OM
start flute "Flute Music" YT_KEY_FLUTE
echo DONE
