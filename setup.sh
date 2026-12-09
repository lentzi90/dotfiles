#!/usr/bin/env bash

PERSONA="${PERSONA:-private}"
DRY_RUN=${DRY_RUN:-false}
if [[ $# -eq 1 ]]; then
  echo "Usage: setup.sh"
  echo "Supports the following environment variables:"
  echo "  PERSONA: The persona to use (default: private, alt. work, sandbox)"
  echo "  DRY_RUN: If set to true, will not make any changes (default: false)"
  exit 1
fi

echo "Setting up dotfiles using persona: ${PERSONA}"
echo "Dry run mode: ${DRY_RUN}"

# Function to create links maintaining directory structure.
# Skips functions.txt: that's the persona's function-allowlist (consumed
# separately below), not a file to place in $HOME.
create_links() {
  local source_dir=$1
  
  find "${source_dir}" -type f -not -name "functions.txt" | while read -r file; do
    # Get the relative path of the file within the source directory
    relative_path=${file#${source_dir}/}
    
    # Create the target directory if it doesn't exist
    target_dir="${HOME}/$(dirname "${relative_path}")"
    
    if [[ "${DRY_RUN}" == "true" ]]; then
      echo "mkdir -p \"${target_dir}\""
      echo "ln --symbolic --force \"$(pwd)/${file}\" \"${HOME}/${relative_path}\""
    else
      mkdir -p "${target_dir}"
      ln --symbolic --force "$(pwd)/${file}" "${HOME}/${relative_path}"
    fi
  done
}

# Create symbolic links for files in the PERSONA directory
echo "Setting up files from ${PERSONA} persona..."
create_links "${PERSONA}"

# Create symbolic links for files in the common directory
echo "Setting up files from common..."
create_links "common"

# common-host holds files that assume this is a persistent host machine (Zed
# config, nono sandbox profiles, MCP server wrappers that read host secrets
# via gh/secret-tool) — not appropriate for ephemeral/no-secrets personas like
# "sandbox".
if [[ "${PERSONA}" == "sandbox" ]]; then
  echo "Skipping common-host (not applicable to sandbox persona)."
else
  echo "Setting up files from common-host..."
  create_links "common-host"
fi

# Determine which functions/*.sh files this persona wants.
#
# A persona can restrict this with a "functions.txt" allowlist (one filename
# per line, relative to functions/, blank lines and #-comments ignored). This
# matters for personas like "sandbox" that must not source functions assuming
# host secrets, SSH/GPG agents, or sandbox/VM orchestration tools. If no
# functions.txt is present, every file in functions/ is used (unchanged
# behaviour for existing personas).
FUNCTIONS_LIST="${PERSONA}/functions.txt"
if [[ -f "${FUNCTIONS_LIST}" ]]; then
  echo "Restricting functions to allowlist in ${FUNCTIONS_LIST}..."
  selected_functions=()
  while IFS= read -r line; do
    # Strip comments and surrounding whitespace, skip blanks.
    line="${line%%#*}"
    line="$(echo "${line}" | xargs)"
    [[ -z "${line}" ]] && continue
    if [[ -f "functions/${line}" ]]; then
      selected_functions+=("functions/${line}")
    else
      echo "  Warning: ${FUNCTIONS_LIST} lists 'functions/${line}', but it does not exist. Skipping." >&2
    fi
  done < "${FUNCTIONS_LIST}"
else
  selected_functions=($(find functions -type f))
fi

# Fedora uses .bashrc.d directory to source files in .bashrc, and auto-sources
# everything it finds there — so only the selected functions may be linked in,
# not the full functions/ directory.
echo "Setting up function files..."
mkdir -p "${HOME}/.bashrc.d"
for file in "${selected_functions[@]}"; do
  if [[ "${DRY_RUN}" == "true" ]]; then
    echo "ln --symbolic --force \"$(pwd)/${file}\" \"${HOME}/.bashrc.d/\""
  else
    ln --symbolic --force "$(pwd)/${file}" "${HOME}/.bashrc.d/"
  fi
done

# Source functions in .bashrc
# Note that .bashrc sources .bash_aliases so we add there to not pollute .bashrc
echo "Setting up bash aliases..."

if [[ "${DRY_RUN}" == "true" ]]; then
  echo 'sed -i.bak "/# dotfiles functions Start/,/# dotfiles functions End/d" "${HOME}/.bash_aliases"'
  echo 'echo "# dotfiles functions Start" >> "${HOME}/.bash_aliases"'
else
  touch "${HOME}/.bash_aliases"
  sed -i.bak "/# dotfiles functions Start/,/# dotfiles functions End/d" "${HOME}/.bash_aliases"
  echo "# dotfiles functions Start" >> "${HOME}/.bash_aliases"
fi

for file in "${selected_functions[@]}"; do
  if [[ "${DRY_RUN}" == "true" ]]; then
    echo "echo source \"$(pwd)/${file}\" >> \"${HOME}/.bash_aliases\""
  else
    echo "source \"$(pwd)/${file}\"" >> "${HOME}/.bash_aliases"
  fi
done

if [[ "${DRY_RUN}" == "true" ]]; then
  echo 'echo "# dotfiles functions End" >> "${HOME}/.bash_aliases"'
else
  echo "# dotfiles functions End" >> "${HOME}/.bash_aliases"
fi

# Import the PGP key (skipped for personas that don't want a signing
# identity, e.g. "sandbox" — ephemeral/no-secrets environments where signing
# happens on the host, not in-session).
if [[ "${PERSONA}" == "sandbox" ]]; then
  echo "Skipping PGP key import for sandbox persona (no signing identity)."
else
  echo "Importing PGP key..."
  if [[ "${DRY_RUN}" == "true" ]]; then
    echo "gpg --import \"$(pwd)/public.asc\""
  else
    gpg --import "$(pwd)/public.asc"
  fi
fi

# Remember which persona was used, so that dotfiles_update (see
# functions/dotfiles.sh) can reuse it later without having to be told again.
DOTFILES_STATE_DIR="${HOME}/.config/dotfiles"
echo "Storing selected persona (${PERSONA}) for future updates..."
if [[ "${DRY_RUN}" == "true" ]]; then
  echo "mkdir -p \"${DOTFILES_STATE_DIR}\""
  echo "echo \"${PERSONA}\" > \"${DOTFILES_STATE_DIR}/persona\""
else
  mkdir -p "${DOTFILES_STATE_DIR}"
  echo "${PERSONA}" > "${DOTFILES_STATE_DIR}/persona"
fi
