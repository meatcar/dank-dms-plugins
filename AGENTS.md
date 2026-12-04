## Codebase: DankMaterialShell plugins

```
flake.nix          # inputs only
nix/flake-modules/ # flake parts: devshell.nix, treefmt.nix, screenshots.nix
<pluginDir>/       # one plugin: plugin.json + *.qml (+ *.js, translations/)
plugins/           # custom DMS registry: <id>.json per plugin (repo + path)
```

Read `CONTRIBUTING.md` before touching `scripts/`.

## Principles

- Conventional Commits, scope = plugin directory. Atomic, logically distinct commits.
- Ask before network or out-of-workspace actions.

## Commands (repo root)

- `direnv exec .`: run commands
- `nix fmt`: format (run after every source edit)
- `nix flake check`: validate flake outputs (CI)
- `sandbox [pluginDir...]`: isolated DMS (bwrap + nested niri), safe for untested code
- `sandbox-ipc <args>`: `dms ipc` against the sandboxed shell, e.g. `call plugins reload <id>`
- `deploy [--live] [pluginDir...]`: symlink into the live shell (or restore the registry install)
- `dms ipc call plugins reload <pluginId>`: hot-reload in the live shell after edits
- `nix run .#screenshots`: regenerate README and registry screenshots (headless, fake data)

## Plugins

- `plugin.json` `id` is camelCase and equals the registry entry `id`; `name` must match too.
- Keep `plugins/<id>.json` in sync with `plugin.json`: `description`, `capabilities`, `requires_dms`.
- Root component by `type`: widget/daemon `PluginComponent`, desktop `DesktopPluginComponent`,
  launcher `QtObject`. Import only `qs.Common`, `qs.Services`, `qs.DCommon.Widgets`, `qs.Widgets`, `qs.Modules.Plugins`,
  and in settings pages `qs.Modules.Settings.Widgets` (`SettingsGroup`, `SettingsRow`, … as in DMS's own settings).
  Use `D*` widgets from `qs.DCommon.Widgets`; `Dank*` wrappers are deprecated in Dux Shell 2.0.
- Bump `version` in `plugin.json` with every user-visible change.
- Docs: https://danklinux.com/docs/dankmaterialshell/plugin-development

## Nix

- Formatters (`treefmt-nix`): `nixfmt`, `deadnix`+`statix` (lint), `shfmt`, `oxfmt`, `qmlformat`.

## Agent skills

### Issue tracker

GitHub Issues on meatcar/dank-dms-plugins. See `docs/agents/issue-tracker.md`.

### Triage labels

The five defaults. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context. See `docs/agents/domain.md`.

### Delivery

Done when pushed to main; ask before pushing (public repo). See `docs/agents/delivery.md`.
