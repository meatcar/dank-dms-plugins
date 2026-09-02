import QtQuick
import Quickshell.Io
import qs.Services
import "agenda.js" as Agenda

Item {
    id: root

    property var pluginService: null
    property string pluginId: "calendarAgenda"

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
    }

    Timer {
        interval: 10 * 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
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
