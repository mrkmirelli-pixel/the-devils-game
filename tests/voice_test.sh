#!/bin/bash
cd "$(dirname "$0")/.."
godot --headless --path . -s tests/voice_test.gd -- --role=host > /tmp/vh.txt 2>&1 &
sleep 3
godot --headless --path . -s tests/voice_test.gd -- --role=client > /tmp/vc.txt 2>&1
wait
grep -h "VOICE\|ERROR" /tmp/vh.txt /tmp/vc.txt
