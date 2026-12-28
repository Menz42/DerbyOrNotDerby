#!/bin/sh
# Builds the game on the player's machine, from the player's own disc. Usage: tools/build_game.sh "/path/Destruction Derby (Europe).cue"
# Prints "progress 0.5 text" lines for launchers; the details go to build-log.txt.
cd "$(dirname "$0")/.." || exit 1
LOG="$PWD/build-log.txt"; DISC="$1"; OUT=build-release
if [ "$(cat $OUT/version.txt 2>/dev/null)" = "$(cat VERSION)" ] && [ -f $OUT/DerbyOrNotDerby_Game ]; then echo "progress 1 Already built"; exit 0; fi
: > "$LOG"; rm -f $OUT/version.txt
[ -n "$RECOMPLAUNCHER_DATA" ] && export RETCOMM_DATA_HOME="$RECOMPLAUNCHER_DATA/cache/retcomm"
say() { echo "$*" >> "$LOG"; }
stop() { [ -n "$1" ] && say "$1"; tail -n 8 "$LOG"; exit 1; }
PY="${PSXRECOMP_PYTHON:-$(command -v python3)}"
"$PY" -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null || stop "Python 3.11 or newer is needed. Install it, then try again: https://www.python.org/downloads/"
# From a source checkout: the two tools of framework_pins.txt. The download for players already holds them.
get() { [ -e "$1/$2" ] && return 0; say "Downloading $1"; rm -rf "$1"; git clone -q "https://github.com/RetroPortingToolKit/$1" "$1" >> "$LOG" 2>&1 && git -C "$1" checkout -q "$3" >> "$LOG" 2>&1 && git -C "$1" submodule update -q --init --recursive >> "$LOG" 2>&1; }
pin() { sed -n "s/^$1=.*(\([0-9a-f]*\)).*/\1/p" framework_pins.txt; }
get psxrecomp psxrecomp_cli.py "$(pin psxrecomp)" || stop; get recomp-ui CMakeLists.txt "$(pin recomp-ui)" || stop
if ! grep -q g_spu_host_mute psxrecomp/runtime/include/spu.h; then git -C psxrecomp apply "$PWD/tools/psxrecomp.patch" >> "$LOG" 2>&1 || stop; fi
echo "progress 0.05 Reading the disc"; say "Step 1 of 2: reading the disc"
"$PY" psxrecomp/psxrecomp_cli.py generate --config game.toml --project-root . --disc "$DISC" >> "$LOG" 2>&1 || stop
echo "progress 0.3 Compiling, 5 to 20 minutes"; say "Step 2 of 2: compiling"
"$PY" psxrecomp/psxrecomp_cli.py rebuild --config game.toml --project-root . --build-dir $OUT --exe-basename DerbyOrNotDerby_Game --no-pgo >> "$LOG" 2>&1 || stop
[ -f $OUT/DerbyOrNotDerby_Game ] || stop "The compiled game is missing"
cp VERSION $OUT/version.txt; say "Done"; echo "progress 1 Done"
