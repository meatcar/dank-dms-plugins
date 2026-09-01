# dank-dms-plugins

meatcar's plugins for [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell).

One plugin per top-level directory. Each directory holds its own `plugin.json` and is
published to the [plugin registry](https://github.com/AvengeMedia/dms-plugin-registry)
as a monorepo entry (`repo` + `path`).

## Plugins

- [helloWorld](./helloWorld): smoke test, a greeting in the bar

## Development

```sh
ln -s $PWD/<pluginDir> ~/.config/DankMaterialShell/plugins/<pluginDir>
dms ipc call plugins reload <pluginId>   # after each edit
dms ipc call plugins status <pluginId>
```

`nix fmt` formats nix, json, markdown, and qml. `nix flake check` is what CI runs.
