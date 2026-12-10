#!/usr/bin/env bash
# Run by the factory when a job starts. Checks the Salesforce CLI and the demo org login. Changes nothing.
set -euo pipefail
SF=${SF:-sf}
command -v "$SF" >/dev/null || SF="$HOME/.local/bin/sf"
[ -x "$(command -v "$SF" || true)" ] || { echo "Salesforce CLI (sf) not found"; exit 1; }
export SF_DISABLE_TELEMETRY=true
"$SF" --version | head -1
"$SF" org display -o "${SF_ORG:-fsc-demo}" >/dev/null 2>&1 || { echo "The org alias ${SF_ORG:-fsc-demo} is not logged in on this machine. Ask the owner; do not log in yourself."; exit 1; }
echo "org ${SF_ORG:-fsc-demo} is available"
