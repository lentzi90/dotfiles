#!/bin/bash
# Wrapper script for lanbaoshen/mcp-jenkins (https://github.com/lanbaoshen/mcp-jenkins).
#
# Requirements:
#   - uv (the server is run with `uvx mcp-jenkins`, or mcp-jenkins directly if
#     it is installed)
#
# The server is started with --read-only, so tools that change Jenkins state
# (build_item, stop_build, run_groovy_script, ...) are not exposed.
#
# Credentials are read from ${HOME}/.config/jenkins-mcp/env.
# The env file is a plain shell snippet:
#
#     JENKINS_URL=https://jenkins.example.com
#     JENKINS_USERNAME=<username>
#     JENKINS_PASSWORD=<api token>
#
# JENKINS_USER and JENKINS_TOKEN are accepted as aliases for the last two.
#
# Usage (in Zed settings.json):
#   "context_servers": {
#     "jenkins-mcp": {
#       "command": "jenkins-mcp.sh"
#     }
#   }

set -euo pipefail

ENV_FILE="${JENKINS_MCP_ENV_FILE:-${XDG_CONFIG_HOME:-${HOME}/.config}/jenkins-mcp/env}"

if [[ -r "${ENV_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
fi

if [[ -z "${JENKINS_URL:-}" ]]; then
  echo "Error: JENKINS_URL is not set. Create ${ENV_FILE}" >&2
  exit 1
fi

# mcp-jenkins reads JENKINS_URL, JENKINS_USERNAME and JENKINS_PASSWORD from the
# environment, so no credentials end up on the command line. Also accept the
# shorter JENKINS_USER / JENKINS_TOKEN names in the env file.
export JENKINS_USERNAME="${JENKINS_USERNAME:-${JENKINS_USER:-}}"
export JENKINS_PASSWORD="${JENKINS_PASSWORD:-${JENKINS_TOKEN:-}}"
if command -v mcp-jenkins &>/dev/null; then
  exec mcp-jenkins --read-only --transport stdio
elif command -v uvx &>/dev/null; then
  exec uvx mcp-jenkins --read-only --transport stdio
fi

echo "Error: neither mcp-jenkins nor uvx is installed (see the header of $0)" >&2
exit 1
