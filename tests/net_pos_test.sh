#!/bin/bash
# two processes: host and client over loopback; both must see two ready humans and the start signal
cd "$(dirname "$0")/.."
godot --headless --path . -s tests/net_pos_test.gd -- --role=host > /tmp/nh.txt 2>&1 &
sleep 4
godot --headless --path . -s tests/net_pos_test.gd -- --role=client > /tmp/nc.txt 2>&1
wait
grep NET /tmp/nh.txt /tmp/nc.txt
