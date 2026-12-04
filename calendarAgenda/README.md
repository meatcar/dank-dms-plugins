# Calendar Agenda

Never miss a call. Calendar Agenda puts your next [khal](https://github.com/pimutils/khal)
events in the Dux Shell bar as live countdowns, joins meetings in one click, and reminds
you five minutes before each call.

![Countdown chips in the bar and the Upcoming panel](https://raw.githubusercontent.com/meatcar/dank-dms-plugins/main/calendarAgenda/screenshots/bar.png)

- **Countdown chips** in bars and docks: "in 15 minutes", shortening to "15m" as space runs out.
  Click a chip to open its meeting link; right-click for the panel.
- **Upcoming and Agenda tabs**: what's on now and next, or the full two-day agenda.
- **Call reminders** five minutes before a call, with a **Join call** button.
- **`:cal` in the launcher**: join the current or next meeting, or open any event.
- **Everywhere**: bar, dock, desktop widget, Dash tab and card, and Control Center tile, all
  fed by one khal poller.

| Reminder                                                                                                                            | Launcher                                                                                                                  |
| ----------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| ![Call reminder with Join](https://raw.githubusercontent.com/meatcar/dank-dms-plugins/main/calendarAgenda/screenshots/reminder.png) | ![:cal launcher](https://raw.githubusercontent.com/meatcar/dank-dms-plugins/main/calendarAgenda/screenshots/launcher.png) |

## Requirements

Dux Shell 2.0 or later with its khal calendar integration, `notify-send`, and `xdg-open`.

## Widgets

Add Calendar Agenda to a bar or dock for compact countdown chips. Left-click an event to open
its link. Right-click anywhere on the widget, including an event chip, to open the two-day
Agenda. Horizontal docks stack countdowns above titles and allow longer titles than bars.
Compact bars keep the terse countdown.

The same panel is also a desktop widget, a Dash tab and overview card, and a Control Center
tile with an expandable detail panel. Add each through its context's widget picker. All of
them share one calendar service and daemon, so more widgets do not start more khal pollers.

## Settings

- **Default panel view**: Upcoming or Agenda.
- **Hide when idle**: collapse the bar or dock widget when no timed events are ongoing or
  starting within **Lookahead**. Desktop, Dash, and Control Center stay available.
- **Lookahead** and **Group window**: how far ahead to look, and which events count as "next".
- **Countdown only**, **Show "ago"**, **Max bar section length**: bar and dock variants can
  override these and **Hide when idle** independently.
- **Hidden duplicate titles** and **Hidden duplicate URL keywords**: filter Upcoming, not the
  full Agenda.
- **Open links with**: defaults to `xdg-open`.

## Call detection

Calendar Agenda checks event URLs, locations, and descriptions for meeting links. The
built-in **Meeting link keywords** require a matching provider hostname and a join path.
Provider homepages, Zoom recordings, support articles, and Teams channel links do not count
as calls. Ordinary event links stay clickable.

Custom keywords match URL fragments; use a specific hostname and room path to avoid false
positives. Remove a provider to disable its detection, or clear the setting to disable call
detection.

Join actions on notifications recheck the latest calendar data. Cancelled, rescheduled,
ended, or no-longer-callable events do not open; an unchanged event uses its current meeting
URL.

## Development

Run the classification and reminder tests with `node --test calendarAgenda/agenda.test.cjs`.
