#!/usr/bin/env bash
# Check your change against the demo org WITHOUT changing the org. Safe to run from several jobs at once.
# Runs every Apex test class in the repo. Do not deploy or publish: the factory does that after merge.
set -euo pipefail
cd "$(dirname "$0")/.."
export SF_DISABLE_TELEMETRY=true
SF=${SF:-$HOME/.local/bin/sf}
[ -x "$SF" ] || SF=sf
ORG=${SF_ORG:-fsc-demo}
M=force-app/main/default
# Static check first (no org needed): dashboard components must read grouped Summary or Matrix reports.
python3 scripts/check-dashboards.py --self-test
python3 scripts/check-dashboards.py "$M"
args=()
for t in $(grep -rl "@IsTest" "$M/classes" --include=*.cls | xargs -n1 basename | sed 's/\.cls$//' | sort -u); do args+=(-t "$t"); done
dirs=()
for d in classes objects reportTypes permissionsets flows lwc flexipages applications reports dashboards tabs digitalExperiences; do [ -d "$M/$d" ] && dirs+=(-d "$M/$d"); done
"$SF" project deploy start -o "$ORG" --dry-run --test-level RunSpecifiedTests "${args[@]}" "${dirs[@]}" --wait 30
echo "check-only deploy and tests passed"
