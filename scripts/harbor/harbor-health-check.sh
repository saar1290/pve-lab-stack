#! /bin/bash

HARBOR_HOSTNAME=$1
CURRENT_PASSWORD=$2

# Initial health check by getting the status code from Harbor ping endpoint
STATUS_CODE=$(curl -k -o /dev/null -s -w "%{http_code}\n" https://${HARBOR_HOSTNAME}/api/v2.0/ping)

# Wait until Harbor is healthy
while [ "$STATUS_CODE" -ne 200 ]; do
  echo "Waiting for Harbor to be healthy ⌚... Current status code: $STATUS_CODE"
  sleep 10
  STATUS_CODE=$(curl -k -o /dev/null -s -w "%{http_code}\n" https://${HARBOR_HOSTNAME}/api/v2.0/ping)
done
echo "Harbor is healthy 🩺"

# Check if Harbor is reachable with authenticated API call
if [ "$STATUS_CODE" -eq 200 ]; then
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