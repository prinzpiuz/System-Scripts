#!/bin/bash
# Pick the default audio output from a menu. PipeWire-native: reads the graph
# with pw-dump, switches with wpctl, moves running streams with pw-metadata.
set -euo pipefail

# dmenu is X11-only; fuzzel provides the same stdin/stdout menu on Wayland
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
  MENU="fuzzel --dmenu"
else
  MENU="dmenu -i"
fi

dump=$(pw-dump)

current_sink=$(jq -r '.[]
  | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default")
  | .metadata[] | select(.key == "default.audio.sink") | .value.name' <<<"$dump")

# The onboard (PCI) card exposes either its analog or its HDMI outputs depending
# on the active profile; switch to the other profile so its sinks appear.
card_id=$(jq -r 'first(.[]
  | select(.type == "PipeWire:Interface:Device"
           and (.info.props["device.name"] // "" | test("pci"))))
  | .id' <<<"$dump")

if echo "$current_sink" | grep -qi "hdmi"; then
  want_profile="output:analog-stereo"
else
  want_profile="output:hdmi-stereo"
fi

if [ -n "$card_id" ]; then
  # wpctl set-profile takes a profile index, not a name
  profile_index=$(jq -r --argjson id "$card_id" --arg p "$want_profile" '.[]
    | select(.id == $id) | .info.params.EnumProfile[]?
    | select(.name == $p) | .index' <<<"$dump")
  if [ -n "$profile_index" ]; then
    wpctl set-profile "$card_id" "$profile_index"
    # Wait for the new sinks to appear, then re-read the graph
    sleep 0.5
    dump=$(pw-dump)
  else
    echo "audio-output-menu: profile $want_profile not found on device $card_id" >&2
  fi
fi

declare -A sink_id sink_name
menu_items=()
while IFS=$'\t' read -r id name desc; do
  sink_id["$desc"]=$id
  sink_name["$desc"]=$name
  menu_items+=("$desc")
done < <(jq -r '.[]
  | select(.type == "PipeWire:Interface:Node" and .info.props["media.class"] == "Audio/Sink")
  | [.id, .info.props["node.name"], (.info.props["node.description"] // .info.props["node.name"])]
  | @tsv' <<<"$dump")

if [ ${#menu_items[@]} -eq 0 ]; then
  echo "audio-output-menu: pw-dump listed no Audio/Sink nodes" >&2
  exit 1
fi

choice=$(printf '%s\n' "${menu_items[@]}" | $MENU) || exit 1
[ -z "$choice" ] && exit 1

wpctl set-default "${sink_id[$choice]}"

# Streams without a target already follow the new default, but streams pinned
# to another sink (e.g. moved earlier) do not; point every stream at it.
jq -r '.[]
  | select(.type == "PipeWire:Interface:Node" and .info.props["media.class"] == "Stream/Output/Audio")
  | .id' <<<"$dump" |
  while read -r stream_id; do
    pw-metadata -n default "$stream_id" target.object "${sink_name[$choice]}" Spa:String >/dev/null
  done

dunstify "Audio Output Switched $choice"
