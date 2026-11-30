#!/usr/bin/env bash
# Encodes the music and ambience loops tools/audio/retro_music.gd renders (DECISIONS JU16 as amended) into the files
# the game keeps under assets/audio/music/: Ogg Vorbis, mono, the music at quality MUSIC_Q and the ambience at AMB_Q,
# written bit-exact (-fflags +bitexact, no metadata) so the same WAV always gives the same Ogg. Each file is then
# decoded again (16-bit raw, for retro_music.gd --check: its exact length and its join) and measured: seconds, bytes,
# the mean and peak level (ffmpeg volumedetect) and the integrated loudness (ffmpeg ebur128, LUFS). Run it from Git
# Bash; it needs ffmpeg with libvorbis on the PATH.
#
# Usage: encode_music.sh <wav_dir> <out_dir> [<decoded_dir>]
#   Reads <wav_dir>/*.wav, writes <out_dir>/<name>.ogg and (when given) <decoded_dir>/<name>.raw, and prints
#   "<name>.ogg<TAB>seconds<TAB>bytes<TAB>mean dB<TAB>peak dB<TAB>LUFS" for each file.
set -u
if [ $# -lt 2 ]; then
  echo "usage: encode_music.sh <wav_dir> <out_dir> [<decoded_dir>]" >&2
  exit 2
fi
WAV="$1"
OUT="$2"
DEC="${3:-}"
MUSIC_Q="1.5"
AMB_Q="1"
command -v ffmpeg >/dev/null || { echo "ffmpeg is not on the PATH" >&2; exit 2; }
mkdir -p "$OUT"
[ -n "$DEC" ] && mkdir -p "$DEC"
status=0
for in in "$WAV"/*.wav; do
  [ -f "$in" ] || continue
  name="$(basename "$in" .wav)"
  q="$MUSIC_Q"
  case "$name" in ambience_*) q="$AMB_Q" ;; esac
  ogg="$OUT/$name.ogg"
  if ! ffmpeg -hide_banner -nostdin -loglevel error -y -i "$in" -map_metadata -1 -fflags +bitexact \
      -flags:a +bitexact -ac 1 -c:a libvorbis -q:a "$q" "$ogg"; then
    echo "encoding failed: $in" >&2
    status=1
    continue
  fi
  if [ -n "$DEC" ]; then
    ffmpeg -hide_banner -nostdin -loglevel error -y -i "$ogg" -f s16le -acodec pcm_s16le "$DEC/$name.raw"
  fi
  seconds=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$ogg" </dev/null)
  bytes=$(wc -c < "$ogg" | tr -d ' ')
  levels=$(ffmpeg -hide_banner -nostdin -i "$ogg" -af volumedetect -f null - 2>&1)
  mean=$(printf '%s' "$levels" | sed -n 's/.*mean_volume: \(-\?[0-9.]*\) dB.*/\1/p')
  peak=$(printf '%s' "$levels" | sed -n 's/.*max_volume: \(-\?[0-9.]*\) dB.*/\1/p')
  lufs=$(ffmpeg -hide_banner -nostdin -i "$ogg" -af ebur128 -f null - 2>&1 | sed -n 's/^ *I: *\(-\?[0-9.]*\) LUFS.*/\1/p' | tail -1)
  printf '%s.ogg\t%.3f\t%s\t%s\t%s\t%s\n' "$name" "$seconds" "$bytes" "$mean" "$peak" "$lufs"
done
exit $status
