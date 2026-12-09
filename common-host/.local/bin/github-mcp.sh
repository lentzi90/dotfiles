#!/bin/bash
# Wrapper script for github-mcp-server that reads the GitHub PAT
# from the gh CLI's credential store.
#
# Token lookup order:
#   1. GITHUB_PERSONAL_ACCESS_TOKEN, if set
#   2. ~/.config/github-mcp/token (e.g. a read-only fine-grained PAT on the
#      dev VM, which has no gh login)
#   3. gh CLI credential store (gh auth login)
#
# Requirements:
#   - github-mcp-server binary installed
#   - one of the token sources above
#   - github-mcp-server binary installed
#
# Usage (in Zed settings.json):
#   "context_servers": {
#     "github-mcp": {
#       "command": "github-mcp.sh"
#     }
#   }

set -euo pipefail

if ! command -v github-mcp-server &>/dev/null; then
  echo "Error: github-mcp-server is not installed" >&2
  exit 1
fi

token_file="${XDG_CONFIG_HOME:-${HOME}/.config}/github-mcp/token"
token="${GITHUB_PERSONAL_ACCESS_TOKEN:-}"
if [[ -z "${token}" && -r "${token_file}" ]]; then
  token=$(tr -d '[:space:]' <"${token_file}")
fi
if [[ -z "${token}" ]] && command -v gh &>/dev/null; then
  token=$(gh auth token 2>/dev/null) || true
fi
if [[ -z "${token}" ]]; then
  echo "Error: no GitHub token. Set GITHUB_PERSONAL_ACCESS_TOKEN, write ${token_file}, or run: gh auth login" >&2
  exit 1
fi

export GITHUB_PERSONAL_ACCESS_TOKEN="${token}"
exec github-mcp-server --toolsets "default,notifications,actions" --read-only stdio
