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
- [calendarAgenda](./calendarAgenda): khal calendar events, meeting links, and call reminders

### Calendar Agenda widgets

Add Calendar Agenda to a bar or dock for compact countdown chips. Left-click an
event to open its link. Right-click anywhere on the widget, including an event
chip, to open the two-day Agenda. The panel has Upcoming and Agenda tabs.
Horizontal docks stack countdowns above titles and allow longer titles than bars.
When space permits, countdowns read "in 15 minutes" or "15 minutes ago". They
shorten to "in 15 min" and then "15m" as the available width decreases. Compact
bars keep the terse countdown.

The same panel is also available as a desktop widget, a Dash tab and overview
card, and a Control Center tile with an expandable detail panel. Add each through
its context's widget picker. All contexts share the existing calendar service and
daemon, so adding widgets does not start more khal pollers.

Plugin settings include a default panel view and an opt-in **Hide when idle**
setting. Idle means no ongoing or upcoming timed events within **Lookahead**.
The whole bar or dock widget collapses, without leaving an empty icon pill.
Desktop, Dash, and Control Center remain accessible. Bar and dock variants can
override idle hiding and the existing compact-display settings independently.
Duplicate-title and URL filters affect Upcoming, not the full Agenda.

### Calendar Agenda call detection

Calendar Agenda checks event URLs, locations, and descriptions for meeting links.
The built-in meeting keywords require a matching provider hostname and a join path.
Provider homepages, Zoom recordings, support articles, and Teams channel links do
not count as calls. Ordinary event links remain clickable.

Google redirects at `google.com/url` and `www.google.com/url`, using `q` or `url`,
and Outlook SafeLinks at `safelinks.protection.outlook.com` or its subdomains, using
`url`, are unwrapped locally. No redirect requests are sent. Encoded passcodes and
destination fragments are preserved. HTML attribute ampersands are decoded once;
plain URL text is not treated as HTML.

The first recognized meeting wins, in URL, location, then description order.
A later Zoom link can supply a password only for the same host and join path,
without losing or conflicting with existing parameters or a fragment. The intact
link is selected; URL pieces are never merged. Links to other rooms and conflicting
passwords do not override the first meeting.

Invitation scans read up to 65,536 characters per field and 128 URL candidates per
event. URLs over 8,192 characters, candidates cut by the field limit, malformed
wrapper targets, and links with more than three wrapper layers are skipped.

Custom meeting keywords still match case-sensitive URL fragments. Use a specific hostname and
room path to avoid false positives. Remove a provider from the keywords to disable
its detection, or clear the setting to disable all call detection. Normalization
and ordinary-link opening still work with detection disabled.

Notification Join actions recheck the latest loaded calendar data and meeting
keywords. Cancelled, rescheduled, ended, or no-longer-callable events do not open;
an unchanged occurrence uses its current meeting URL.

Run the classification and reminder regression tests with
`node --test calendarAgenda/agenda.test.cjs`.

## Development

Plugins use the `D*` widgets from `qs.DCommon.Widgets`. Development scripts target
`${XDG_CONFIG_HOME:-~/.config}/dms`; state and cache also live under `dms` in their
respective XDG directories. The shell handles settings migration. Calendar Agenda
keeps its existing per-bar variants, launcher commands, and daemon reminders.

```sh
sandbox [pluginDir...]                   # throwaway DMS in nested niri, inside bubblewrap
sandbox-ipc call plugins reload <id>     # talk to the sandboxed shell from the host
deploy [pluginDir...]                    # put it in the live bar: symlink, enable, reload
deploy --live [pluginDir...]             # back to the registry install (or unlink)
dms ipc call plugins reload <id>         # live shell, after each edit
```

See [CONTRIBUTING.md](./CONTRIBUTING.md) for how the sandbox works and what it protects.

`nix fmt` formats nix, json, markdown, and qml. `nix flake check` is what CI runs.
