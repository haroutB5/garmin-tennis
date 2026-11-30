#!/usr/bin/env bash
# Build the unit-test .prg and run every (:test) in the venu3 simulator.
# Output: tools/sim/out/unit/monkeydo.log (results printed at the end).
set -euo pipefail
cd "$(dirname "$0")"
unset NODE_ENV
bash /home/harout/Claude/AI/dev-team/tools/heavy-job.sh --label rallytally-test-build -- env TEST=1 ./build.sh venu3
rm -rf tools/sim/out/unit
MDARGS=-t WAIT=5 tools/sim/run-sim.sh bin/rallytally-test-venu3.prg venu3 tools/sim/out/unit
sed -n '/^RESULTS/,$p' tools/sim/out/unit/monkeydo.log
grep -q "^PASSED" tools/sim/out/unit/monkeydo.log
