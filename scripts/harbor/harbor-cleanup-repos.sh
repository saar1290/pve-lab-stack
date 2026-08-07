#!/bin/bash
# harbor-cleanup-repos.sh
# Deletes all repositories inside every Harbor project.
# Intended to run remotely on the Harbor LXC as a Terraform destroy provisioner
# before the projects are removed, to avoid deletion failures caused by
# non-empty projects.
#
# Usage: harbor-cleanup-repos.sh <harbor_hostname> <admin_password>

HARBOR_HOSTNAME=$1
ADMIN_PASSWORD=$2

if [ -z "$HARBOR_HOSTNAME" ] || [ -z "$ADMIN_PASSWORD" ]; then
  echo "Usage: $0 <harbor_hostname> <admin_password>" >&2
  exit 1
fi

# Ensure jq is available (Harbor LXC is Debian/Ubuntu-based)
if ! command -v jq &> /dev/null; then
  echo "Installing jq..."
  apt-get install -y jq -qq > /dev/null 2>&1
fi

BASE_URL="https://${HARBOR_HOSTNAME}"
PAGE_SIZE=100

echo "Starting Harbor repository cleanup on ${BASE_URL} ..."

# ── helpers ──────────────────────────────────────────────────────────────────

delete_repos_in_project() {
  local project_name="$1"
  local repo_page=1

  while true; do
    local repos
    repos=$(curl -k -s -u "admin:${ADMIN_PASSWORD}" \
      "${BASE_URL}/api/v2.0/projects/${project_name}/repositories?page=${repo_page}&page_size=${PAGE_SIZE}")

    local repo_count
    repo_count=$(echo "$repos" | jq '. | length')

    if [ "$repo_count" -eq 0 ]; then
      break
    fi

    # Each repository name returned by the API is "<project>/<repo>[/<sub>...]".
    # The DELETE path expects only the part after the project prefix,
    # with any remaining "/" URL-encoded as "%2F".
    while IFS= read -r full_name; do
      # Strip the leading "<project_name>/" prefix
      local repo_name="${full_name#${project_name}/}"
      # URL-encode "/" for nested image paths
      local encoded_repo
      encoded_repo=$(echo "$repo_name" | sed 's|/|%2F|g')

      local http_code
      http_code=$(curl -k -s -o /dev/null -w "%{http_code}" \
        -X DELETE -u "admin:${ADMIN_PASSWORD}" \
        "${BASE_URL}/api/v2.0/projects/${project_name}/repositories/${encoded_repo}")

      if [ "$http_code" -eq 200 ] || [ "$http_code" -eq 202 ]; then
        echo "  Deleted: ${full_name} ✅"
      elif [ "$http_code" -eq 404 ]; then
        echo "  Already gone: ${full_name} (404) ⚠️"
      else
        echo "  Failed to delete: ${full_name} (HTTP ${http_code}) ❌"
      fi
    done < <(echo "$repos" | jq -r '.[].name')

    repo_page=$((repo_page + 1))
  done
}

# ── main ─────────────────────────────────────────────────────────────────────

project_page=1

while true; do
  projects=$(curl -k -s -u "admin:${ADMIN_PASSWORD}" \
    "${BASE_URL}/api/v2.0/projects?page=${project_page}&page_size=${PAGE_SIZE}")

  project_count=$(echo "$projects" | jq '. | length')

  if [ "$project_count" -eq 0 ]; then
    break
  fi

  while IFS= read -r project_name; do
    echo "Cleaning project: ${project_name}"
    delete_repos_in_project "$project_name"
  done < <(echo "$projects" | jq -r '.[].name')

  project_page=$((project_page + 1))
done

echo "Harbor repository cleanup completed 🧹"
