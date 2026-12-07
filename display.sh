#!/bin/bash
# display.sh - i3 + dmenu display switcher
# Handles: laptop panel, 4K monitor (144 DPI), 1080p external (96 DPI)

INTERNAL_OUTPUT="eDP-1"
WALLPAPER="$HOME/Pictures/wallpaper.jpg"
DMENU_FONT="DejaVu Sans Mono-14"

DPI_HIDPI=144      # 27" 4K monitor
DPI_NORMAL=96      # laptop panel and 1080p external

# Detect whichever external output is actually connected.
EXTERNAL_OUTPUT=$(xrandr | grep -E '^(HDMI|DP|DVI|VGA)[^ ]* connected' \
                  | head -n1 | cut -d' ' -f1)

# Decide the right DPI for the connected external by checking whether it
# advertises a 4K (3840-wide) mode. 4K panel -> hidpi; otherwise normal.
external_dpi() {
    if [ -n "$EXTERNAL_OUTPUT" ] && \
       xrandr | grep -A20 "^$EXTERNAL_OUTPUT connected" | grep -q '3840x2160'; then
        echo "$DPI_HIDPI"
    else
        echo "$DPI_NORMAL"
    fi
}

choices="Laptop\nExternal\nDual\nClone"
chosen=$(echo -e "$choices" | dmenu -i -fn "$DMENU_FONT")

set_dpi() {
    echo "Xft.dpi: $1" | xrdb -merge
}

refresh_desktop() {
    [ -f "$WALLPAPER" ] && feh --bg-fill "$WALLPAPER"
    i3-msg restart >/dev/null 2>&1
}

if [ -z "$EXTERNAL_OUTPUT" ] && [ "$chosen" != "Laptop" ]; then
    notify-send "display.sh" "No external display detected"
    exit 1
fi

case "$chosen" in
    External)
        xrandr --output "$INTERNAL_OUTPUT" --off \
               --output "$EXTERNAL_OUTPUT" --auto --primary
        set_dpi "$(external_dpi)" ;;

    Laptop)
        xrandr --output "$INTERNAL_OUTPUT" --auto --primary \
               --output "$EXTERNAL_OUTPUT" --off
        set_dpi "$DPI_NORMAL" ;;

    Clone)
        xrandr --output "$INTERNAL_OUTPUT" --auto \
               --output "$EXTERNAL_OUTPUT" --auto --same-as "$INTERNAL_OUTPUT"
        set_dpi "$DPI_NORMAL" ;;

    Dual)
        xrandr --output "$INTERNAL_OUTPUT" --auto \
               --output "$EXTERNAL_OUTPUT" --auto --right-of "$INTERNAL_OUTPUT" --primary
        set_dpi "$DPI_NORMAL" ;;

    *) exit 0 ;;
esac

refresh_desktop
