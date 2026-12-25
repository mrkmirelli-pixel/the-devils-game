#!/bin/bash
# usage: tests/shoot.sh <scene.tscn> [user args...]  renders with Mesa software GL under Xvfb
cd "$(dirname "$0")/.."
export PATH=$HOME/bin:$PATH
S=$1; shift
timeout ${STIME:-300} xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --resolution 1280x800 --rendering-driver opengl3 $S -- "$@" 2>&1 | grep -E "ERROR|SAVED|SCRIPT|HIDE"
