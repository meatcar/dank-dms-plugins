# dank-dms-plugins

meatcar's plugins for [Dux Shell](https://github.com/duxlabs-dev/dux-shell), formerly
DankMaterialShell. Requires Dux Shell 2.0 or later; the command and service remain `dms`.

One plugin per top-level directory. Each directory holds its own `plugin.json` and is
published to the [plugin registry](https://github.com/AvengeMedia/dms-plugin-registry)
as a monorepo entry (`repo` + `path`).

## Plugins

- [helloWorld](./helloWorld): smoke test, a greeting in the bar
- [puck](./puck): talk to Amp's Puck from the bar, launcher (`:puck`), dash, and desktop
- [amp](./amp): fuzzy-pick Amp threads and Puck conversations from the launcher (`:amp`)

### Calendar Agenda call detection

Calendar Agenda checks event URLs, locations, and descriptions for meeting links.
The built-in meeting keywords require a matching provider hostname and a join path.
Provider homepages, Zoom recordings, support articles, and Teams channel links do
not count as calls. Ordinary event links remain clickable.

Custom meeting keywords still match URL fragments. Use a specific hostname and
room path to avoid false positives. Remove a provider from the keywords to disable
its detection, or clear the setting to disable all call detection.

Notification Join actions recheck the latest loaded calendar data and meeting
keywords. Cancelled, rescheduled, ended, or no-longer-callable events do not open;
an unchanged occurrence uses its current meeting URL.

Run the classification and reminder regression tests with
`node --test calendarAgenda/agenda.test.cjs`.

## Development

Plugins use the `D*` widgets from `qs.DCommon.Widgets`. Development scripts target
`${XDG_CONFIG_HOME:-~/.config}/dms`; state and cache also live under `dms` in their
respective XDG directories. The shell handles settings migration. Calendar Agenda
keeps its per-bar variants and existing bar, popout, launcher, and daemon interfaces;
it does not add a Dash tab or overview card.

```sh
sandbox [pluginDir...]                   # throwaway DMS in nested niri, inside bubblewrap
sandbox-ipc call plugins reload <id>     # talk to the sandboxed shell from the host
deploy [pluginDir...]                    # put it in the live bar: symlink, enable, reload
deploy --live [pluginDir...]             # back to the registry install (or unlink)
dms ipc call plugins reload <id>         # live shell, after each edit
```

See [CONTRIBUTING.md](./CONTRIBUTING.md) for how the sandbox works and what it protects.

`nix fmt` formats nix, json, markdown, and qml. `nix flake check` is what CI runs.
