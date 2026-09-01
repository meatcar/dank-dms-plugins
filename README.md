# dank-dms-plugins

meatcar's plugins for [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell).

One plugin per top-level directory. Each directory holds its own `plugin.json` and is
published to the [plugin registry](https://github.com/AvengeMedia/dms-plugin-registry)
as a monorepo entry (`repo` + `path`).

## Plugins

- [helloWorld](./helloWorld): smoke test, a greeting in the bar

## Development

```sh
sandbox [pluginDir...]                   # throwaway DMS in nested niri, inside bubblewrap
sandbox-ipc call plugins reload <id>     # talk to the sandboxed shell from the host
deploy [pluginDir...]                    # put it in the live bar: symlink, enable, reload
deploy --live [pluginDir...]             # back to the registry install (or unlink)
dms ipc call plugins reload <id>         # live shell, after each edit
```

The sandbox gets a fake `$HOME` and runtime dir under `$XDG_RUNTIME_DIR/dms-sandbox/<name>/`
(`SANDBOX=<name>`, default `default`), seeded from the live `settings.json` with the
plugins enabled and bar widgets placed. The repo is mounted read-only; only the host
Wayland socket and the system DBus are shared. Nothing it does reaches your real config.

`nix fmt` formats nix, json, markdown, and qml. `nix flake check` is what CI runs.
