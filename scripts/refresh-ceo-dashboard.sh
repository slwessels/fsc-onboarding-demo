#!/usr/bin/env bash
# Refresh the CEO Monday dashboard through the API. The dashboard shows "No data" until it is refreshed
# (after a deploy, or after the seed script). Looks the dashboard up by DeveloperName, so no id is stored here.
# Usage: scripts/refresh-ceo-dashboard.sh [org alias]   (default fsc-demo)
# Other dashboard: DASHBOARD=CoinIT_Customer_360 scripts/refresh-ceo-dashboard.sh
set -euo pipefail
export SF_DISABLE_TELEMETRY=true
SF=${SF:-$HOME/.local/bin/sf}
[ -x "$SF" ] || SF=sf
ORG=${1:-${SF_ORG:-fsc-demo}}
NAME=${DASHBOARD:-CoinIT_CEO_Monday}
ID=$("$SF" data query -o "$ORG" -q "SELECT Id FROM Dashboard WHERE DeveloperName='$NAME'" --json |
  python3 -c "import json,sys; r=json.load(sys.stdin)['result']['records']; print(r[0]['Id'] if r else '')")
[ -n "$ID" ] || { echo "Dashboard $NAME not found in $ORG. Deploy it first." >&2; exit 1; }
"$SF" api request rest -o "$ORG" -X PUT "/services/data/v62.0/analytics/dashboards/$ID" > /dev/null
echo "Refresh started for $NAME. Give it about a minute, then open the dashboard."
