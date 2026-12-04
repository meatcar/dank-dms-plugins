import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "agenda.js" as Agenda

Item {
    id: root

    property var pluginService: null
    property string pluginId: "calendarAgenda"
    property var notifiedCalls: ({})

    onPluginServiceChanged: checkCallReminders()

    function meetingKeywords() {
        const value = pluginService ? pluginService.loadPluginData(pluginId, "meetingKeywords", Agenda.DEFAULT_KEYWORDS) : Agenda.DEFAULT_KEYWORDS;
        return Agenda.parseKeywords(value);
    }

    function openLink(url) {
        const command = pluginService ? pluginService.loadPluginData(pluginId, "browserCommand", "xdg-open") : "xdg-open";
        Quickshell.execDetached(Agenda.browserArgs(command, url));
    }

    function notifyCall(ev, now) {
        const minutes = Math.max(1, Math.ceil((ev.start.getTime() - now.getTime()) / 60000));
        const summary = minutes === 1 ? "Call in 1 minute" : "Call in " + minutes + " minutes";
        const notification = callNotificationComponent.createObject(root, {
            occurrence: Agenda.occurrenceKey(ev),
            summary: summary,
            body: ev.title
        });
        notification.running = true;
    }

    function currentEvents(now) {
        const events = [];
        for (let off = -1; off < 2; off++) {
            const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + off);
            for (const ev of CalendarService.getEventsForDate(day))
                events.push(ev);
        }
        return events;
    }

    function joinCall(occurrence) {
        const now = new Date();
        const url = Agenda.reminderJoinUrl(currentEvents(now), occurrence, now, meetingKeywords());
        if (url)
            openLink(url);
    }

    function checkCallReminders() {
        const now = new Date();
        const plan = Agenda.planCallReminders(currentEvents(now), now, 5, meetingKeywords(), notifiedCalls);
        for (const ev of plan.due)
            notifyCall(ev, now);
        notifiedCalls = plan.notified;

        reminderTimer.stop();
        if (plan.nextDelayMs >= 0) {
            reminderTimer.interval = Math.max(1, plan.nextDelayMs);
            reminderTimer.start();
        }
    }

    // NOTE: the one poller for all surfaces: bar widgets and the launcher only read
    // CalendarService + the colorById global var, so N instances cost one khal spawn.
    function refresh() {
        const now = new Date();
        let start = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
        let end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 3);
        // NOTE: loadEvents replaces eventsByDate and the shared range wholesale;
        // union with the current range so we never shrink what e.g. DankDash loaded.
        if (CalendarService._rangeSet) {
            if (CalendarService.lastStartDate < start)
                start = CalendarService.lastStartDate;
            if (CalendarService.lastEndDate > end)
                end = CalendarService.lastEndDate;
        }
        CalendarService.loadEvents(start, end);
        colorProcess.running = true;
        checkCallReminders();
    }

    Timer {
        interval: 10 * 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        id: reminderTimer

        repeat: false
        onTriggered: root.checkCallReminders()
    }

    Connections {
        target: CalendarService

        function onEventsByDateChanged() {
            root.checkCallReminders();
        }
    }

    Connections {
        target: root.pluginService

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId)
                root.checkCallReminders();
        }
    }

    Component {
        id: callNotificationComponent

        Process {
            id: callNotification

            required property string occurrence
            required property string summary
            required property string body

            command: ["notify-send", "--urgency=critical", "--app-name=Calendar Agenda", "--icon=material:calendar_month", "--action=join=Join call", "--wait", summary, body]

            stdout: StdioCollector {
                onStreamFinished: {
                    if (text.trim() === "join")
                        root.joinCall(callNotification.occurrence);
                }
            }

            onExited: destroy()
        }
    }

    Process {
        id: colorProcess

        command: ["khal", "list", "--json", "title", "--json", "start-date", "--json", "start-time", "--json", "calendar-color", "today", "2d"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                // NOTE: key mirrors CalendarKhalBackend's eventId so colors join onto CalendarService events
                const map = {};
                for (const line of text.split("\n")) {
                    if (!line.trim().startsWith("["))
                        continue;
                    try {
                        for (const ev of JSON.parse(line)) {
                            const key = ev.title + "_" + ev["start-date"] + "_" + (ev["start-time"] || "allday");
                            map[key] = Agenda.normalizeColor(ev["calendar-color"]);
                        }
                    } catch (e) {}
                }
                if (root.pluginService)
                    root.pluginService.setGlobalVar(root.pluginId, "colorById", map);
            }
        }
    }
}
