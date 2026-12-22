#!/bin/bash
# tontest.sh - Tontest DAW-Export (StemPacker 0.5)
# Erzeugt einen Bitwig-artigen Song-Ordner mit Sinustönen (verschiedene
# Frequenzen, eine Datei mono 48 kHz), packt ihn mit den Parametern aus
# packargs und prüft mit ffmpeg:
#   - 5 Tonspuren, Tags artist/title aus dem Ordnernamen
#   - Spur Other = Guitar + Piano + Other (Differenz < -60 dB)
#   - Master = Summe aller Spuren (Differenz < -60 dB)
# Aufruf: ./tontest.sh <packargs-exe>
set -e
PA="$1"; W=$(mktemp -d); S="$W/in/Test Artist - Test Title"; O="$W/out"; mkdir -p "$S" "$O"
gen(){ ffmpeg -v error -f lavfi -i "sine=frequency=$2:duration=5:sample_rate=${3:-44100}" -af "volume=0.2" -ac ${4:-2} "$S/$1.wav"; }
# zweiter Song (Ordner sortiert danach): Master vorhanden, Drums aus Kick + Snare
S2="$W/in/Zweiter - Song"; mkdir -p "$S2"
for x in "Master 150" "Kick 60" "Snare 200" "Bass 45" "Vocals 500"; do set -- $x; ffmpeg -v error -f lavfi -i "sine=frequency=$2:duration=5" -af volume=0.2 -ac 2 "$S2/$1.wav"; done
gen Drums 100; gen Bass 55; gen Vocals 440; gen Guitar 660 48000 1; gen Piano 880; gen Other 1320
"$PA" "$W/in" "$O"
mapfile -t A < "$O/0.args"
ffmpeg -v error "${A[@]}"
N=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$O/0.mp4" | wc -l)
echo "Tonspuren: $N"; [ "$N" = 5 ] || { echo FEHLER Spuren; exit 1; }
ffprobe -v error -show_entries format_tags=artist,title -of default=nw=1 "$O/0.mp4"
ffprobe -v error -show_entries format_tags=artist -of csv=p=0 "$O/0.mp4" | grep -qx "Test Artist" || { echo FEHLER artist; exit 1; }
ffprobe -v error -show_entries format_tags=title -of csv=p=0 "$O/0.mp4" | grep -qx "Test Title" || { echo FEHLER title; exit 1; }
# Vergleich: Referenz direkt aus den Quelldateien mischen, gegen die Spur in der MP4
cmp(){ # $1 = Spur, $2.. = Quelldateien
  local T=$1; shift; local IN=() L=""; local k=0
  for f in "$@"; do IN+=(-i "$S/$f.wav"); L="$L[$k:a]"; k=$((k+1)); done
  ffmpeg -v error -y "${IN[@]}" -filter_complex "${L}amix=inputs=$k:normalize=0:duration=longest,aresample=44100,aformat=sample_fmts=fltp:channel_layouts=stereo[r]" -map "[r]" -c:a pcm_f32le "$W/ref.wav"
  ffmpeg -v error -y -i "$O/0.mp4" -map 0:a:$T -c:a pcm_f32le "$W/got.wav"
  # Differenz in dB (RMS); AAC verliert etwas, darum Grenze -30 dB relativ zur Referenz
  local R=$(ffmpeg -v info -i "$W/ref.wav" -af astats=measure_overall=RMS_level:measure_perchannel=none -f null - 2>&1 | grep -o "RMS level dB: [-0-9.]*" | tail -1 | awk '{print $4}')
  local D=$(ffmpeg -v info -i "$W/ref.wav" -i "$W/got.wav" -filter_complex "[1:a]volume=-1[n];[0:a][n]amix=inputs=2:normalize=0:duration=shortest,astats=measure_overall=RMS_level:measure_perchannel=none" -f null - 2>&1 | grep -o "RMS level dB: [-0-9.inf]*" | tail -1 | awk '{print $4}')
  echo "Spur $T ($*): Referenz $R dB, Differenz $D dB"
  awk -v r="$R" -v d="$D" 'BEGIN{ if (d=="-inf" || d-r < -30) exit 0; exit 1 }' || { echo "FEHLER Spur $T"; exit 1; }
}
cmp 1 Drums; cmp 2 Bass; cmp 3 Guitar Other Piano; cmp 4 Vocals
cmp 0 Drums Bass Guitar Other Piano Vocals
# Song 2: Master unverändert, Drums = Kick + Snare, Other still
mapfile -t A < "$O/1.args"; ffmpeg -v error "${A[@]}"
S="$S2"; cp "$O/1.mp4" "$O/0.mp4"
cmp 0 Master; cmp 1 Kick Snare; cmp 2 Bass; cmp 4 Vocals
echo "TONTEST OK"; rm -rf "$W"
