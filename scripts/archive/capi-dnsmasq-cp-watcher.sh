#!/usr/bin/env bash
set -euo pipefail

: "${WORKLOAD_KUBECONFIG:?WORKLOAD_KUBECONFIG is required}"
: "${DNS_SERVER_IP:?DNS_SERVER_IP is required}"
: "${DNS_CONTROL_PLANE_RECORD_PATTERN:?DNS_CONTROL_PLANE_RECORD_PATTERN is required}"
: "${DNS_SSH_KEY_PATH:?DNS_SSH_KEY_PATH is required}"

WATCH_INTERVAL_SECONDS="${WATCH_INTERVAL_SECONDS:-10}"
DNS_SSH_USER="${DNS_SSH_USER:-root}"
REMOTE_RECORD_FILE="/etc/dnsmasq.d/capi-control-plane.conf"

if [[ "${DNS_CONTROL_PLANE_RECORD_PATTERN}" != *"%d"* ]]; then
  echo "DNS_CONTROL_PLANE_RECORD_PATTERN must include %d placeholder, got: ${DNS_CONTROL_PLANE_RECORD_PATTERN}" >&2
  exit 1
fi

last_digest=""

while true; do
  cp_nodes="$(kubectl --kubeconfig "${WORKLOAD_KUBECONFIG}" get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{range .items[*]}{.metadata.name}{"|"}{range .status.addresses[?(@.type=="InternalIP")]}{.address}{end}{"\n"}{end}' 2>/dev/null | sed '/^$/d' | sort -t '|' -k1,1 || true)"

  if [[ -n "${cp_nodes}" ]]; then
    tmp_file="$(mktemp)"
    mappings=()
    index=1
    {
      echo "# Managed by capi-dnsmasq-cp-watcher.sh"
      echo "# Do not edit manually"
      while IFS='|' read -r node_name node_ip; do
        if [[ -z "${node_ip}" ]]; then
          continue
        fi

        record_name="$(printf "${DNS_CONTROL_PLANE_RECORD_PATTERN}" "${index}")"
        echo "address=/${record_name}/${node_ip}"
        mappings+=("${record_name}=${node_ip}")
        index=$((index + 1))
      done <<< "${cp_nodes}"
    } > "${tmp_file}"

    digest="$(sha256sum "${tmp_file}" | awk '{print $1}')"
    if [[ "${digest}" != "${last_digest}" ]]; then
      ssh -i "${DNS_SSH_KEY_PATH}" -o StrictHostKeyChecking=no "${DNS_SSH_USER}@${DNS_SERVER_IP}" "cat > ${REMOTE_RECORD_FILE} && (systemctl reload dnsmasq || systemctl restart dnsmasq)" < "${tmp_file}"
      last_digest="${digest}"
      if [[ ${#mappings[@]} -gt 0 ]]; then
        echo "Updated control-plane DNS records: ${mappings[*]}"
      fi
    fi

    rm -f "${tmp_file}"
  fi

  sleep "${WATCH_INTERVAL_SECONDS}"
done
