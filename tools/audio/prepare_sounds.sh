#!/usr/bin/env bash
# Converts sound files from the CC0 packs (DECISIONS JU3) into the game's form: Ogg Vorbis (quality 5), peak-normalised
# to -1 dBFS, so a cue's volume_db is the only level that differs between cues (UI_DESIGN 32.3). Used for the
# listening board's candidates (JU4) and for the files a cue keeps under assets/audio/<pack>/. Run it from Git Bash; it
# needs ffmpeg with libvorbis on the PATH. It only reads the source files (downloads are data, never run).
#
# Usage: prepare_sounds.sh <list.tsv> <source_root> <out_dir>
#   list.tsv: one file a line, "<pack>/<name>.ogg<TAB><path under source_root>[<TAB><ffmpeg audio filter>]" ("#" starts
#   a comment line). The optional third column derives a sound from a pack file where the packs have none that fits
#   (JU3: "a missing sound reuses a neighbour" through pitch and filters; step 2's jingles, heartbeat and toll): an
#   ffmpeg -af filtergraph applied before the normalisation, written down so the file can be made again.
#   Writes <out_dir>/<pack>/<name>.ogg and prints "<pack>/<name>.ogg<TAB>seconds<TAB>peak dB before<TAB>bytes".
#   Files already in <out_dir> are converted again (the list is the record).
set -u
if [ $# -ne 3 ]; then
  echo "usage: prepare_sounds.sh <list.tsv> <source_root> <out_dir>" >&2
  exit 2
fi
LIST="$1"
SRC="$2"
OUT="$3"
TARGET_PEAK="-1.0"
command -v ffmpeg >/dev/null || { echo "ffmpeg is not on the PATH" >&2; exit 2; }
status=0
while IFS=$'\t' read -r name source filter || [ -n "${name:-}" ]; do
  name="${name%$'\r'}"
  source="${source%$'\r'}"
  filter="${filter:-}"
  filter="${filter%$'\r'}"
  case "$name" in ""|\#*) continue ;; esac
  in="$SRC/$source"
  if [ ! -f "$in" ]; then
    echo "missing source: $in" >&2
    status=1
    continue
  fi
  mkdir -p "$OUT/$(dirname "$name")"
  pre=""
  if [ -n "$filter" ]; then
    # asetpts renumbers the samples: after adelay, apad or aecho the Ogg muxer otherwise writes a last granule that
    # cuts the file's stated length short of its audio (a 0.9 s jingle read as 0.33 s).
    pre="$filter,asetpts=N/SR/TB,"
  fi
  peak=$(ffmpeg -hide_banner -nostdin -i "$in" -af "${pre}volumedetect" -f null - 2>&1 | sed -n 's/.*max_volume: \(-\?[0-9.]*\) dB.*/\1/p')
  peak="${peak:-0.0}"
  gain=$(awk -v t="$TARGET_PEAK" -v p="$peak" 'BEGIN { printf "%.2f", t - p }')
  if ! ffmpeg -hide_banner -nostdin -loglevel error -y -i "$in" -map_metadata -1 -af "${pre}volume=${gain}dB" \
      -c:a libvorbis -q:a 5 "$OUT/$name"; then
    echo "conversion failed: $in" >&2
    status=1
    continue
  fi
  seconds=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/$name" </dev/null)
  bytes=$(wc -c < "$OUT/$name" | tr -d ' ')
  printf '%s\t%.3f\t%s\t%s\n' "$name" "$seconds" "$peak" "$bytes"
done < "$LIST"
exit $status
