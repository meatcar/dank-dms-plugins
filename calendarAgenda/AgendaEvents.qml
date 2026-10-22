import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "agenda.js" as Agenda

QtObject {
    id: root

    property var config: ({})
    readonly property date now: clock.date
    readonly property int lookaheadHours: setting("lookaheadHours", 12)
    readonly property bool showAgo: setting("showAgo", true)
    readonly property var keywords: Agenda.parseKeywords(setting("meetingKeywords", Agenda.DEFAULT_KEYWORDS))
    property var colorById: PluginService.getGlobalVar("calendarAgenda", "colorById", {})

    function setting(key, fallback) {
        return config[key] !== undefined ? config[key] : SettingsData.getPluginSetting("calendarAgenda", key, fallback);
    }

    function decorate(ev) {
        const link = Agenda.findLink(ev, keywords);
        return Object.assign({}, ev, {
            link: link.url,
            meeting: link.meeting,
            time: Agenda.timeLabel(ev, SettingsData.use24HourClock),
            calColor: colorById[ev.id] || ev.color || ""
        });
    }

    readonly property var upcoming: {
        const events = [];
        const horizon = new Date(now.getTime() + lookaheadHours * 3600000);
        for (const day = new Date(now.getFullYear(), now.getMonth(), now.getDate()); day <= horizon; day.setDate(day.getDate() + 1)) {
            for (const ev of CalendarService.getEventsForDate(day))
                events.push(ev);
        }
        return Agenda.upcomingEvents(events, now, {
            lookaheadHours: lookaheadHours,
            clusterMinutes: setting("clusterMinutes", 15),
            hiddenDuplicateTitles: setting("hiddenDuplicateTitles", ""),
            hiddenDuplicateUrlKeywords: setting("hiddenDuplicateUrlKeywords", "")
        }).map(ev => decorate(ev));
    }

    readonly property var days: {
        const result = [];
        for (let offset = 0; offset < 2; offset++) {
            const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset);
            result.push({
                label: offset === 0 ? "Today" : "Tomorrow",
                events: Agenda.agendaForDay(CalendarService.getEventsForDate(day), now).map(ev => decorate(ev))
            });
        }
        return result;
    }

    function relativeLabel(ev, style) {
        return Agenda.relativeLabel(ev, now, showAgo, style);
    }

    function openLink(url) {
        if (url)
            Quickshell.execDetached(Agenda.browserArgs(setting("browserCommand", "xdg-open"), url));
    }

    property SystemClock clock: SystemClock {
        precision: SystemClock.Minutes
    }

    property Connections colors: Connections {
        target: PluginService

        function onGlobalVarChanged(pluginId, name) {
            if (pluginId === "calendarAgenda" && name === "colorById")
                root.colorById = PluginService.getGlobalVar(pluginId, name, {});
        }
    }
}
