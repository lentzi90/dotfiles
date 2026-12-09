# dotfiles

Simply dotfiles

```bash
# Dry run
DRY_RUN=true ./setup.sh
# Specify persona to use
PERSONA=work ./setup.sh
PERSONA=private ./setup.sh
PERSONA=sandbox ./setup.sh
```

## Personas

| Persona   | For                                              | Has secrets / identity? |
|-----------|---------------------------------------------------|--------------------------|
| `work`    | Your persistent work machine/devcontainer          | Yes (git signing, MCP tokens, devpod config) |
| `private` | Your persistent personal machine                   | Yes (git signing) |
| `sandbox` | Ephemeral, no-secrets environments: disposable containers (e.g. `devbox`), one-off cloud VMs, CI runners | No |

`sandbox` is deliberately minimal: it only links `common/` (agent skills,
yamlfmt config) and an explicit allowlist of `functions/*.sh` files
(`sandbox/functions.txt` — currently just shell completions). It skips:

- `common-host/` — files that assume a persistent host machine: Zed config,
  nono sandbox profiles, and the MCP server wrappers that read host secrets
  via `gh`/`secret-tool`. None of that is meaningful *inside* a sandbox.
- PGP key import — no signing identity is set up; sign and push from the
  host instead.
- Any persona-specific directory (no `.gitconfig`, no SSH/GPG material).
- Host/VM-lifecycle functions like `devvm.sh`, `sbx.sh`, `workstation.sh`,
  `agents.sh`, `ssh.sh` — these manage *other* machines or sandboxes from a
  host, and are not applicable (or are actively unsafe to assume available)
  from inside one.

Other personas can similarly restrict which `functions/*.sh` files get
sourced by adding a `<persona>/functions.txt` (one filename per line, `#`
comments and blank lines ignored). Without one, all of `functions/` is
sourced, which is the existing behaviour for `work` and `private`.

`setup.sh` remembers the persona you used (in `~/.config/dotfiles/persona`).
Once it has run at least once, you can pull the latest changes and re-apply
the setup with the same persona using the `dotfiles_update` shell function
(from `functions/dotfiles.sh`, sourced via `.bash_aliases`):

```bash
dotfiles_update
```

`dotfiles_update` refuses to touch anything if the repo has uncommitted
changes, and only pulls if it can fast-forward cleanly (`git pull --ff-only`),
so it will never leave the repo in a conflicted state. Note:
`dotfiles_update` itself comes from `functions/dotfiles.sh`, which is not in
`sandbox/functions.txt` — ephemeral environments are expected to be
recreated rather than updated in place.
