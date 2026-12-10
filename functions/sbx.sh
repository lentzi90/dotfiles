# Start microsandbox (msb) dev sandboxes with credentials from the keyring.
#
# The sandboxes get their tokens as msb secrets: the guest only sees a
# placeholder, and msb substitutes the real value on the host side for the
# allowed hosts. msb resolves those secrets from the host environment when the
# sandbox starts, so the tokens must be exported at every `msb start`. This
# wrapper reads them from the keyring and starts the sandbox.
#
# Tokens:
#   GITHUB_COPILOT_TOKEN  Long-lived OAuth token from `goose configure` (GitHub
#                         Copilot provider), stored by goose in the keyring.
#                         Goose exchanges it for short-lived Copilot API tokens
#                         itself, so nothing needs refreshing.
#   GH_TOKEN              Fine-grained PAT for gh/Copilot CLI. Store it once:
#                           secret-tool store --label='devbox GH_TOKEN' \
#                             service devbox username gh-token

# sbx_start [name]
# Start the sandbox (default: box) with tokens from the keyring, then dockerd.
sbx_start() (
    local name=${1:-box}
    GITHUB_COPILOT_TOKEN=$(secret-tool lookup service goose username secrets 2>/dev/null |
        jq -r '.GITHUB_COPILOT_TOKEN // empty' 2>/dev/null) || GITHUB_COPILOT_TOKEN=
    GH_TOKEN=$(secret-tool lookup service devbox username gh-token 2>/dev/null) || GH_TOKEN=

    if [[ -z ${GITHUB_COPILOT_TOKEN} ]]; then
        echo "sbx: GITHUB_COPILOT_TOKEN not in keyring, run 'command goose configure' (GitHub Copilot)" >&2
        return 1
    fi
    if [[ -z ${GH_TOKEN} ]]; then
        echo "sbx: GH_TOKEN not in keyring, store it with:" >&2
        echo "  secret-tool store --label='devbox GH_TOKEN' service devbox username gh-token" >&2
        return 1
    fi

    # Subshell: the exports end with this function and do not leak into the
    # interactive shell.
    export GITHUB_COPILOT_TOKEN GH_TOKEN
    msb start "${name}" && msb exec "${name}" -- start-dockerd
)

# sbx_create [name]
# Create the sandbox (default: box); `make sandbox` reads GH_TOKEN from the keyring.
sbx_create() {
    make -C "${WORKSPACE_DIR:-${HOME}/workspace}/devbox" sandbox NAME="${1:-box}"
}

# sbx_delete [name]
# Remove the sandbox (default: box). Named volumes (agent state, docker data) are kept.
sbx_delete() {
    make -C "${WORKSPACE_DIR:-${HOME}/workspace}/devbox" sandbox-rm NAME="${1:-box}"
}

# sbx_attach [name]
# Open a bash shell in the sandbox (default: box). Starts it first (with
# tokens from the keyring) if it is stopped; `make shell` then starts dockerd
# and applies the dotfiles. Run `goose` from there.
sbx_attach() {
    local name=${1:-box} out
    if ! out=$(sbx_start "${name}" 2>&1); then
        # Already running is fine, anything else is a real error.
        case ${out} in
        *"already running"*) ;;
        *)
            echo "${out}" >&2
            return 1
            ;;
        esac
    fi
    make -C "${WORKSPACE_DIR:-${HOME}/workspace}/devbox" shell NAME="${name}"
}
