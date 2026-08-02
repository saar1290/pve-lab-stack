#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "$SCRIPT_DIR/repo_tools_mcp.py" --toolset powershell --repo-root "${MCP_REPO_ROOT:-$PWD}"
