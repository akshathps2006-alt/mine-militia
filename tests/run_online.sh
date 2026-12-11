#!/bin/bash
# Starts a local matchmaker (3 s search window), then two headless clients that queue together.
GODOT=${GODOT_BIN:-godot}
export GODOT_BIN=$GODOT MM_WINDOW=3 MM_PORT=${MM_PORT:-18080} MM_PORTS=19000-19020
cd "$(dirname "$0")/.."
python3 server/matchmaker.py > /tmp/mm.log 2>&1 &
MM=$!
sleep 1
fail=0
for MODE in br team; do
  export ONLINE_MODE=$MODE EXPECT_HUMANS=2
  $GODOT --headless --path . --script tests/online.gd > /tmp/c1.log 2>&1 &
  C1=$!
  $GODOT --headless --path . --script tests/online.gd > /tmp/c2.log 2>&1
  wait $C1
  grep -E "FAIL|ONLINE TEST" /tmp/c1.log /tmp/c2.log
  grep -q "ONLINE TEST PASSED" /tmp/c1.log && grep -q "ONLINE TEST PASSED" /tmp/c2.log || fail=1
done
kill $MM 2>/dev/null
pkill -f "server --port" 2>/dev/null
exit $fail
