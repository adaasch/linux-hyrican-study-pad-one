#!/bin/sh
# Light the camera indicator LED while the front camera sensor is powered.
# fuser on /dev/video* is the wrong signal since the PipeWire camera
# integration: pipewire/wireplumber hold the nodes open 24/7 for
# enumeration. The sensor cannot stream without its avdd/dvdd rails, so
# the cam1 fixed-regulator state is the true "camera active" signal.
# (ov5670 runtime_status is useless here: stays "suspended" while
#  streaming - driver powers via s_power/regulators, not runtime PM.)
LED=/sys/class/leds/white:camera-indicator/brightness
echo none > /sys/class/leds/white:camera-indicator/trigger 2>/dev/null
while true; do
    active=0
    for r in /sys/class/regulator/regulator.*; do
        case "$(cat "$r/name" 2>/dev/null)" in
        cam1_*) [ "$(cat "$r/state" 2>/dev/null)" = "enabled" ] && active=1 ;;
        esac
    done
    echo "$active" > "$LED"
    sleep 2
done
