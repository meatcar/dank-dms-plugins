## Codebase: DankMaterialShell plugins

```
flake.nix          # inputs only
nix/flake-modules/ # flake parts: devshell.nix, treefmt.nix
<pluginDir>/       # one plugin: plugin.json + *.qml (+ *.js, translations/)
```

## Principles

- Conventional Commits, scope = plugin directory. Atomic, logically distinct commits.
- Ask before network or out-of-workspace actions.

## Commands (repo root)

- `direnv exec .`: run commands
- `nix fmt`: format (run after every source edit)
- `nix flake check`: validate flake outputs (CI)
- `deploy [pluginDir...]`: symlink into the running shell, enable, reload (`scripts/deploy.sh`)
- `dms ipc call plugins reload <pluginId>`: hot-reload after edits

## Plugins

- `plugin.json` `id` is camelCase and equals the registry entry `id`; `name` must match too.
- Root component by `type`: widget/daemon `PluginComponent`, desktop `DesktopPluginComponent`,
  launcher `QtObject`. Import only `qs.Common`, `qs.Services`, `qs.Widgets`, `qs.Modules.Plugins`.
- Bump `version` in `plugin.json` with every user-visible change.
- Docs: https://danklinux.com/docs/dankmaterialshell/plugin-development

## Nix

- Formatters (`treefmt-nix`): `nixfmt`, `deadnix`+`statix` (lint), `shfmt`, `oxfmt`, `qmlformat`.
