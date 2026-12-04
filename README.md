# dank-dms-plugins

Plugins for [Dux Shell](https://github.com/duxlabs-dev/dux-shell) (formerly
DankMaterialShell): talk to [Amp](https://ampcode.com) from your desktop, and never miss a
meeting.

![Dux Amp and Calendar Agenda on the Dux Shell desktop](./.github/assets/desktop.png)

## Install

Add this repo as a [custom registry](https://duxlabs.dev/docs/dms/plugins-overview#custom-registries),
then install from Settings → Plugins → Browse:

```sh
dms registry add meatcar https://github.com/meatcar/dank-dms-plugins.git
```

Requires Dux Shell 2.0 or later; the command and service remain `dms`.

## [Dux Amp](./duxAmp)

Amp in your shell. Ask Puck from the bar, launcher, dash, or desktop; follow the threads Puck
starts; and jump to any Amp thread with `:amp`. Supports several Amp accounts.

![Puck chat in the bar](./duxAmp/screenshots/bar.png)

## [Calendar Agenda](./calendarAgenda)

Live countdowns to your next [khal](https://github.com/pimutils/khal) events, one-click Join,
and a reminder five minutes before each call. In bars, docks, the desktop, Dash, Control
Center, and the launcher (`:cal`).

![Countdown chips and the Upcoming panel](./calendarAgenda/screenshots/bar.png)

## Development

One plugin per top-level directory, each with its own `plugin.json`. `plugins/*.json` lists
each as a registry entry (`repo` + `path`). [helloWorld](./helloWorld) is a smoke test and is
not in the registry. Development scripts target `${XDG_CONFIG_HOME:-~/.config}/dms`.

```sh
sandbox [pluginDir...]                   # throwaway DMS in nested niri, inside bubblewrap
sandbox-ipc call plugins reload <id>     # talk to the sandboxed shell from the host
deploy [pluginDir...]                    # put it in the live bar: symlink, enable, reload
deploy --live [pluginDir...]             # back to the registry install (or unlink)
dms ipc call plugins reload <id>         # live shell, after each edit
nix run .#screenshots                    # regenerate README and registry screenshots
```

See [CONTRIBUTING.md](./CONTRIBUTING.md) for how the sandbox works and what it protects.

`nix fmt` formats nix, json, markdown, and qml. `nix flake check` is what CI runs.
