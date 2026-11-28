# AGENTS.md

Multi-host NixOS + nix-darwin flake. nixos-unified auto-wires by directory,
flake-parts composes the outputs. Activate with `just a` (never
`darwin-rebuild switch` / `nixos-rebuild switch` directly).

Design reasoning lives in comments next to the code it explains, not in a
separate spec tree. If a fact can be read off the expression, it does not need
a comment; if it cannot — a version-specific trap, a measurement, a constraint
imposed from outside the repo — it belongs right there in the file.

## Hosts

| Host | Platform | Role |
|---|---|---|
| `fedorivns-mbp` | aarch64-darwin | daily driver |
| `fedorivns-homelab` | x86_64-linux | 24/7 headless; shares the ThinkPad's disk |
| `fedorivns-thinkpad` | x86_64-linux | GUI desktop, booted rarely |
| `macbook-DLQX9KQ54V` | aarch64-darwin | corp laptop; name is forced by corp Jamf |

## Auto-wiring

| Path | Becomes |
|---|---|
| `configurations/{nixos,darwin}/<host>/` | a system config |
| `configurations/home/<user>.nix` | a Home Manager config |
| `modules/{nixos,darwin,home}/` | `self.{nixos,darwin,home}Modules.*` |
| `modules/flake/` | flake-parts modules |

Darwin hosts are auto-wrapped with `mkMacosSystem { home-manager = true; }`,
which calls `nix-darwin.lib.darwinSystem` and injects Home Manager. Special args
for Darwin and HM modules: `flake = { self, inputs, config }` and `rosettaPkgs`.
Reach any other input as `flake.inputs.<name>` — no manual `specialArgs`.

`modules/nixos/common/users.nix` is platform-aware and safe to import from
Darwin; it sets `users.users.*` (`/Users/` on Darwin, `/home/` on Linux) and
`home-manager.users.*` from `configurations/home/*.nix`. The rest of
`modules/nixos/common/` is NixOS-only.

## Secrets

- `secrets.yaml` — sops-nix, decrypted at activation. Age key at
  `~/.config/sops/age/keys.txt`.
- `inputs.secrets` — a private flake (`fedor-ivn/nix-secrets`, local checkout
  at `~/projects/nix-secrets/`). Eval-time, SSH-gated, no decryption step.
  Read it as `flake.inputs.secrets.values`.

## Gotchas

- **Untracked files are invisible to Nix.** `git add` a new module before
  building, or it is silently ignored.
- **Host toggles go through an option.** To vary a shared Home Manager module
  per host, declare an enable option in the module and set it from that host's
  `configurations/{darwin,nixos}/<host>/`. Not a platform check, and not a
  machine-identity flag in the shared home config.

## Shell scripts in Nix

- `writeShellApplication` when the script needs runtime packages (list them in
  `runtimeInputs`); `writeShellScriptBin` when it needs none.
- No shebang — Nix adds the bash invocation, so one in the string is inert.
- No `set -euo pipefail` inside `writeShellApplication`; it prepends them.
- No trailing `exit 0`, and no `pkgs.` prefix inside a `with pkgs;` scope.
- A script taking positional arguments validates them up front and prints
  `Usage: <script-name> <arg>` before exiting non-zero.
- Comments say *why*, never what the next line does.

## Claude Code notes

- **Disable RTK temporarily** — set `RTK_DISABLED=1` to bypass the PreToolUse
  rewrite when debugging odd tool output or RTK miscompression.
