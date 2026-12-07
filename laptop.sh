#!/bin/bash
xrandr --output eDP-1 --auto --primary --output DP-1 --off --output HDMI-1 --off
echo "Xft.dpi: 96" | xrdb -merge
i3-msg restart
