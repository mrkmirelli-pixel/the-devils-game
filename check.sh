#!/bin/bash
# quick parse/load check: loads the main scene headless for a few frames, prints script errors
cd "$(dirname "$0")"
timeout 60 godot --headless --path . --quit-after 30 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed|error\(" -A2 | head -20
echo "check done"
