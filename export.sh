#!/usr/bin/env bash
# Export builds into build/<platform>/ for every preset whose export templates are installed.
#   ./export.sh            -> all available presets (release)
#   ./export.sh windows    -> one preset (windows | linux | web | macos)
# macOS: a universal (Intel + Apple Silicon) .app in a .zip, ad-hoc signed, not notarized.
# Templates: Godot editor > Editor > Manage Export Templates, or unpack the official
# Godot_v<ver>_export_templates.tpz into ~/.local/share/godot/export_templates/<ver>.stable/
set -u
cd "$(dirname "$0")"
GODOT="${GODOT:-godot4}"
VER="$("$GODOT" --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)\.([a-z]+).*/\1.\3/')"
TPL="${GODOT_TEMPLATES:-$HOME/.local/share/godot/export_templates/$VER}"
declare -A NAME=([windows]="Windows Desktop" [linux]="Linux" [web]="Web" [macos]="macOS")
declare -A FILE=([windows]="windows_release_x86_64.exe" [linux]="linux_release.x86_64" [web]="web_nothreads_release.zip" [macos]="macos.zip")
declare -A OUT=([windows]="build/windows/MonstersGambit.exe" [linux]="build/linux/MonstersGambit.x86_64" [web]="build/web/index.html" [macos]="build/macos/MonstersGambit.zip")
targets=("${@:-windows linux web}")
[ $# -eq 0 ] && targets=(windows linux web macos)
"$GODOT" --headless --path . --import >/dev/null 2>&1
status=0
for t in "${targets[@]}"; do
  if [ ! -f "$TPL/${FILE[$t]}" ]; then
    echo "skip $t: template $TPL/${FILE[$t]} not installed"
    continue
  fi
  mkdir -p "$(dirname "${OUT[$t]}")"
  if "$GODOT" --headless --path . --export-release "${NAME[$t]}" "${OUT[$t]}" 2>&1 | grep -E "ERROR|error" ; then
    echo "FAILED $t"; status=1
  else
    echo "built $t -> ${OUT[$t]} ($(du -h "${OUT[$t]}" | cut -f1))"
  fi
done
exit $status
