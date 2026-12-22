#!/bin/sh
# Screenshots of the running game. Usage: tools/tour.sh <folder> [seed] [last wave]
cd "$(dirname "$0")/.." || exit 1
timeout 110 xvfb-run -a -s "-screen 0 1920x1080x24" godot --windowed --resolution 1280x720 --audio-driver Dummy -s tests/visual_tour.gd -- "$@"
