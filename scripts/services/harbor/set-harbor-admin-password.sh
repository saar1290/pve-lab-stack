#! /bin/bash

HARBOR_HOSTNAME=$1
NEW_PASSWORD=$2
CURRENT_PASSWORD=$3

echo "Testing if new password is already set..."
BEFORE=$(curl -k -o /dev/null -s -w "%{http_code}\n" --user "admin:${NEW_PASSWORD}" "https://${HARBOR_HOSTNAME}/api/v2.0/users/1")

if [ "$BEFORE" -eq 200 ]; then
  echo "Password is already set to the new password. No changes made 👏"
  exit 0
fi

echo "Attempting to reset password..."
JSON_BODY=$(printf '{"old_password": "%s", "new_password": "%s"}' "${CURRENT_PASSWORD}" "${NEW_PASSWORD}")
RESET_RESPONSE=$(curl -k -s -w "\n%{http_code}" -X PUT --user "admin:${CURRENT_PASSWORD}" -H 'Content-Type: application/json' "https://${HARBOR_HOSTNAME}/api/v2.0/users/1/password" -d "${JSON_BODY}")
RESET_BODY=$(echo "${RESET_RESPONSE}" | head -n -1)
RESET_CODE=$(echo "${RESET_RESPONSE}" | tail -n 1)

if [ "$RESET_CODE" -eq 200 ]; then
  echo "Password reset successfully 🎉"
  exit 0
else
  echo "Error: Failed to reset password with old password. HTTP Code: $RESET_CODE ❌"
  echo "Response: $RESET_BODY"
  # This makes the provider crash here and stop, preventing it from proceeding to the projects!
  exit 1
fi