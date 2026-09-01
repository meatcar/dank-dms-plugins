# Contributing

## Dev loop

Two ways to run a plugin. Both symlink the plugin dir, so edits are picked up on reload.

- `sandbox [pluginDir...]` — a throwaway DMS in a window. Use this for anything untested.
- `deploy [pluginDir...]` — the plugin in the live bar. Use this once it behaves.

`sandbox-ipc call plugins reload <id>` / `dms ipc call plugins reload <id>` after edits.

## The sandbox

**Purpose**: protect files, config, and the live shell from plugin bugs — a stray
`Process { command: ["rm", ...] }`, a hardcoded `~/.config/DankMaterialShell`, a
`saveSettings()` in the wrong instance. It is not a security boundary against a hostile
plugin: GPU, `/sys`, network, and the system DBus are open.

**Shape**: `bwrap` → nested `niri` (1280×800 window) → `dms run`. One process tree, one
lifecycle. Niri creates the nested Wayland socket and hands `WAYLAND_DISPLAY` /
`NIRI_SOCKET` to DMS itself; nothing is plumbed by hand.

**What the box sees**:

| Host resource                  | In the box                         | Why                                                    |
| ------------------------------ | ---------------------------------- | ------------------------------------------------------ |
| `$HOME`                        | `$scratch/home` (fresh each run)   | all writes land here                                   |
| `$XDG_RUNTIME_DIR`             | tmpfs; `$scratch/run` at same path | hides live sockets; see note in script                 |
| host Wayland socket            | bound into `$scratch/run`          | niri needs it to draw its window                       |
| this repo                      | read-only                          | plugins can't corrupt source                           |
| `/nix`, `/etc`, `/sys`, `/usr` | read-only                          |                                                        |
| system DBus                    | shared                             | UPower, NetworkManager, Bluetooth                      |
| session DBus                   | absent                             | blocks gsettings/dconf; DMS autolaunches a private one |
| `/dev/input`                   | absent                             | evdev/hotkey warnings are expected                     |

**Seeding**: live `settings.json`, `plugin_settings.json`, and the first-launch/changelog
markers are copied in; the given plugins are enabled and any `dankbar-widget` is added
to the first bar config if not already placed. `SANDBOX=<name>` gives a second scratch
dir for a parallel iteration.

**Addressing it**: `dms ipc` finds its instance by `WAYLAND_DISPLAY` via
`danklinux-*.session` in `$XDG_RUNTIME_DIR`, then talks to quickshell by pid.
`sandbox-ipc` sets both env vars to the scratch dir's values. This is why the pid
namespace is shared and why the runtime dir has the same path inside and out — both
are annotated in `scripts/sandbox.sh`.

## Checks

`nix fmt`, `nix flake check`, and building the devshell (`nix develop -c true`, runs
shellcheck on the scripts). CI runs `nix flake check`.
