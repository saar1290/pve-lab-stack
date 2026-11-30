#! /bin/bash

HARBOR_HOSTNAME=$1
CURRENT_PASSWORD=$2

# Wait until Harbor core answers the ping endpoint (no auth needed).
# A 401 here means nginx is routing to the wrong container, not that core
# wants a login - see the proxy restart at the end of install-harbor.sh.
MAX_ATTEMPTS=60 # 60 x 10s = 10 minutes
ATTEMPT=0
STATUS_CODE=$(curl -k -o /dev/null -s -w "%{http_code}" "https://${HARBOR_HOSTNAME}/api/v2.0/ping")

while [ "$STATUS_CODE" != "200" ]; do
  ATTEMPT=$((ATTEMPT + 1))
  if [ "$ATTEMPT" -ge "$MAX_ATTEMPTS" ]; then
    echo "Harbor did not come up after $((MAX_ATTEMPTS * 10))s. Last status code: $STATUS_CODE ❌"
    exit 1
  fi
  echo "Waiting for Harbor to be healthy ⌚... Current status code: $STATUS_CODE"
  sleep 10
  STATUS_CODE=$(curl -k -o /dev/null -s -w "%{http_code}" "https://${HARBOR_HOSTNAME}/api/v2.0/ping")
done
echo "Harbor is up 🩺 (ping returned $STATUS_CODE)"

# Check if Harbor is reachable with authenticated API call
if [ "$STATUS_CODE" = "200" ]; then
  AUTH_CODE=$(curl -k -o /dev/null -s -w "%{http_code}\n" -u "admin:${CURRENT_PASSWORD}" -X GET "https://${HARBOR_HOSTNAME}/api/v2.0/systeminfo")
  if [ "$AUTH_CODE" -ne 200 ]; then
    echo "Harbor auth failed with current password. HTTP Code: $AUTH_CODE ❌"
    exit 1
  fi
  echo "Harbor is reachable and authenticated ✅"
else
  echo "Harbor is not reachable ❌"
  exit 1
fi