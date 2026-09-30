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
delete_failed=0

echo "Starting Harbor repository cleanup on ${BASE_URL} ..."

# ── helpers ──────────────────────────────────────────────────────────────────

repository_exists() {
  local project_name="$1"
  local full_name="$2"
  local page=1

  while true; do
    local repos
    repos=$(curl -k -fsS -u "admin:${ADMIN_PASSWORD}" \
      "${BASE_URL}/api/v2.0/projects/${project_name}/repositories?page=${page}&page_size=${PAGE_SIZE}") || return 2

    if echo "$repos" | jq -e --arg full_name "$full_name" 'any(.[]; .name == $full_name)' > /dev/null; then
      return 0
    fi

    local count
    count=$(echo "$repos" | jq '. | length') || return 2
    if [ "$count" -lt "$PAGE_SIZE" ]; then
      return 1
    fi

    page=$((page + 1))
  done
}

delete_repos_in_project() {
  local project_name="$1"
  local project_failed=0

  while true; do
    local repos
    repos=$(curl -k -s -u "admin:${ADMIN_PASSWORD}" \
      "${BASE_URL}/api/v2.0/projects/${project_name}/repositories?page=1&page_size=${PAGE_SIZE}")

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
      local encoded_repo="${repo_name//\//%2F}"
      local response_file
      response_file=$(mktemp)
      local http_code
      http_code=$(curl -k -sS -o "$response_file" -w "%{http_code}" \
        -X DELETE -u "admin:${ADMIN_PASSWORD}" \
        "${BASE_URL}/api/v2.0/projects/${project_name}/repositories/${encoded_repo}")

      # Some Harbor deployments decode encoded slashes before routing; retry
      # nested repository names with the slash encoded twice.
      if [ "$http_code" -eq 404 ] && [[ "$repo_name" == */* ]]; then
        encoded_repo="${repo_name//\//%252F}"
        http_code=$(curl -k -sS -o "$response_file" -w "%{http_code}" \
          -X DELETE -u "admin:${ADMIN_PASSWORD}" \
          "${BASE_URL}/api/v2.0/projects/${project_name}/repositories/${encoded_repo}")
      fi

      if [ "$http_code" -eq 200 ] || [ "$http_code" -eq 202 ]; then
        echo "  Deleted: ${full_name} ✅"
      elif [ "$http_code" -eq 404 ]; then
        repository_exists "$project_name" "$full_name"
        local exists_status=$?

        if [ "$exists_status" -eq 1 ]; then
          echo "  Already gone: ${full_name} (confirmed by Harbor) ⚠️"
        else
          echo "  Failed to delete: ${full_name} (DELETE returned 404; repository still exists or verification failed) ❌"
          echo "  Harbor response: $(cat "$response_file")" >&2
          echo "  Request path: /api/v2.0/projects/${project_name}/repositories/${encoded_repo}" >&2
          delete_failed=1
          project_failed=1
        fi
      else
        echo "  Failed to delete: ${full_name} (HTTP ${http_code}) ❌"
        echo "  Harbor response: $(cat "$response_file")" >&2
        echo "  Request path: /api/v2.0/projects/${project_name}/repositories/${encoded_repo}" >&2
        delete_failed=1
        project_failed=1
      fi
      rm -f "$response_file"
    done < <(echo "$repos" | jq -r '.[].name')

    if [ "$project_failed" -ne 0 ]; then
      break
    fi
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

if [ "$delete_failed" -ne 0 ]; then
  exit 1
fi

echo "Harbor repository cleanup completed 🧹"
