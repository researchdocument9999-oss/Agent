#!/usr/bin/env bash
# Loop Peaceful Musics videos to YouTube Live on 3 stream keys.
# Keys: Codespaces secrets YT_KEY_NATURAL, YT_KEY_OM, YT_KEY_FLUTE (never printed).
# Videos come from the repo's "media" branch (split parts), since YouTube blocks
# downloads from Codespace IPs. Each start rotates which video goes to which stream,
# and each stream plays all videos one after another, forever.
set -u
cd "$(dirname "$0")"
command -v ffmpeg >/dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg)
pkill -f "rtmp://a.rtmp.youtube.com" 2>/dev/null; sleep 2
mkdir -p live
git fetch -q origin media && git --work-tree=live checkout origin/media -- media 2>/dev/null || git archive origin/media media | tar -x -C live
git reset -q
cd live
for p in $(ls media/*.part00 2>/dev/null); do
  base=$(basename "${p%.part00}")
  [ -f "$base" ] || cat media/"$base".part* > "$base"
done
rm -rf media
VIDS=($(ls *.mp4 2>/dev/null | sort)); N=${#VIDS[@]}
echo "Videos ready: $N (${VIDS[*]:-none})"
[ "$N" -eq 0 ] && { echo "no videos"; echo DONE; exit 1; }
OFF=$(cat offset.txt 2>/dev/null || echo 0)
KEYS=(YT_KEY_NATURAL YT_KEY_OM YT_KEY_FLUTE)
for s in 0 1 2; do
  var=${KEYS[$s]}; key="${!var:-}"
  [ -z "$key" ] && { echo "stream $((s+1)): secret $var missing"; continue; }
  order=""; for j in $(seq 0 $((N-1))); do order="$order ${VIDS[$(( (OFF+s+j) % N ))]}"; done
  nohup bash -c "while true; do for f in $order; do ffmpeg -hide_banner -loglevel error -re -i \$f \
      -c copy -f flv 'rtmp://a.rtmp.youtube.com/live2/$key'; sleep 2; done; done" > "s$s.log" 2>&1 &
  echo "stream $((s+1)) ($var): LIVE, playlist:$order"
done
echo $(( OFF + 1 )) > offset.txt
sleep 20; echo "ffmpeg running: $(pgrep -c ffmpeg)"; tail -n 3 s*.log 2>/dev/null
echo DONE
