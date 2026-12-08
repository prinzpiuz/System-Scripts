#!/bin/bash
# Pick the default microphone from a menu. PipeWire-native: reads the graph
# with pw-dump and switches with wpctl.
set -euo pipefail

# dmenu is X11-only; fuzzel provides the same stdin/stdout menu on Wayland
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
  MENU="fuzzel --dmenu"
else
  MENU="dmenu -i"
fi

# PipeWire has no separate monitor sources (unlike PulseAudio), so every
# Audio/Source node is a real input.
declare -A source_id
menu_items=()
while IFS=$'\t' read -r id desc; do
  source_id["$desc"]=$id
  menu_items+=("$desc")
done < <(pw-dump | jq -r '.[]
  | select(.type == "PipeWire:Interface:Node" and .info.props["media.class"] == "Audio/Source")
  | [.id, (.info.props["node.description"] // .info.props["node.name"])]
  | @tsv')

if [ ${#menu_items[@]} -eq 0 ]; then
  echo "audio-input-menu: pw-dump listed no Audio/Source nodes" >&2
  exit 1
fi

choice=$(printf '%s\n' "${menu_items[@]}" | $MENU) || exit 1
[ -z "$choice" ] && exit 1

wpctl set-default "${source_id[$choice]}"

dunstify "Microphone Switched to $choice"
