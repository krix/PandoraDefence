#!/bin/sh
# Screenshots of the running game. Usage: tools/tour.sh <folder> [seed] [last wave] [graphics level 0 to 2]
cd "$(dirname "$0")/.." || exit 1
timeout "${LIMIT:-110}" xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver vulkan --fixed-fps 30 --windowed --resolution "${SIZE:-1280x720}" --audio-driver Dummy -s tests/visual_tour.gd -- "$@"
