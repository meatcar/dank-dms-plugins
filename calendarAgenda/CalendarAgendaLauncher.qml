import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "agenda.js" as Agenda

QtObject {
    id: root

    property var pluginService: null
    property string pluginId: "calendarAgenda"
    property double lastLoadMs: 0

    property Connections calendarConn: Connections {
        target: CalendarService

        function onEventsByDateChanged() {
            if (root.pluginService)
                root.pluginService.requestLauncherUpdate(root.pluginId);
        }
    }

    function cfgStr(key, dflt) {
        return pluginService ? pluginService.loadPluginData(pluginId, key, dflt) : dflt;
    }

    function ensureFresh() {
        const now = new Date();
        // NOTE: the daemon polls; only load here if the shared range doesn't cover
        // our two-day window, and never shrink it (loadEvents replaces the range).
        if (CalendarService._rangeSet && CalendarService.lastStartDate <= now && CalendarService.lastEndDate >= new Date(now.getFullYear(), now.getMonth(), now.getDate() + 2))
            return;
        const nowMs = Date.now();
        if (nowMs - lastLoadMs < 60000)
            return;
        lastLoadMs = nowMs;
        let start = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
        let end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 3);
        if (CalendarService._rangeSet) {
            if (CalendarService.lastStartDate < start)
                start = CalendarService.lastStartDate;
            if (CalendarService.lastEndDate > end)
                end = CalendarService.lastEndDate;
        }
        CalendarService.loadEvents(start, end);
    }

    function eventItem(ev, dayLabel, keywords, use24h) {
        const info = Agenda.findLink(ev, keywords);
        return {
            name: ev.title,
            icon: ev.allDay || ev.isMultiDay ? "material:today" : "material:event",
            comment: dayLabel + " · " + Agenda.timeLabel(ev, use24h) + (info.url ? "" : " · no link"),
            action: info.url ? "open:" + info.url : "none",
            categories: ["Agenda"]
        };
    }

    function commandItem(name, ev, keywords, use24h) {
        const info = Agenda.findLink(ev, keywords);
        return {
            name: name,
            icon: "material:videocam",
            comment: ev.title + " · " + Agenda.timeLabel(ev, use24h),
            action: "open:" + info.url,
            categories: ["Agenda"]
        };
    }

    function getItems(query) {
        ensureFresh();
        const q = String(query || "").trim().toLowerCase();
        const now = new Date();
        const keywords = Agenda.parseKeywords(cfgStr("meetingKeywords", Agenda.DEFAULT_KEYWORDS));
        const use24h = SettingsData.use24HourClock;

        const days = [];
        for (let off = 0; off < 2; off++) {
            const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + off);
            days.push({
                label: off === 0 ? "Today" : "Tomorrow",
                events: Agenda.agendaForDay(CalendarService.getEventsForDate(day), now)
            });
        }

        const meetings = [];
        for (const d of days) {
            for (const ev of d.events) {
                if (!ev.allDay && !ev.isMultiDay && Agenda.findLink(ev, keywords).meeting)
                    meetings.push(ev);
            }
        }
        const ongoing = meetings.filter(ev => ev.start.getTime() <= now.getTime());
        const upcoming = meetings.filter(ev => ev.start.getTime() > now.getTime());

        const items = [];
        const current = ongoing.length > 0 ? ongoing[0] : upcoming[0];
        if (current)
            items.push(commandItem("Join current meeting", current, keywords, use24h));
        if (upcoming.length > 0)
            items.push(commandItem("Join next meeting", upcoming[0], keywords, use24h));
        for (const d of days) {
            for (const ev of d.events)
                items.push(eventItem(ev, d.label, keywords, use24h));
        }

        if (!q)
            return items;
        return items.filter(it => (it.name + " " + it.comment).toLowerCase().includes(q));
    }

    function executeItem(item) {
        if (!item?.action)
            return;
        const sep = item.action.indexOf(":");
        const type = sep === -1 ? item.action : item.action.slice(0, sep);
        const data = sep === -1 ? "" : item.action.slice(sep + 1);
        if (type === "open" && data) {
            Quickshell.execDetached(Agenda.browserArgs(cfgStr("browserCommand", "xdg-open"), data));
        } else if (typeof ToastService !== "undefined") {
            ToastService.showInfo("Calendar Agenda", "No meeting link found");
        }
    }
}
