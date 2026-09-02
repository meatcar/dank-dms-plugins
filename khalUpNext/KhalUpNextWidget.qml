import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.Widgets

PluginComponent {
    id: root

    readonly property int lookaheadHours: pluginData.lookaheadHours || 12
    readonly property int clusterMinutes: pluginData.clusterMinutes || 15
    readonly property int maxTitlePx: pluginData.maxTitlePx || 180

    property var shownEvents: []

    pillClickAction: () => openEvent(shownEvents[0])

    onPluginDataChanged: recompute()
    Component.onCompleted: recompute()

    function openEvent(ev) {
        if (!ev)
            return;
        const url = meetingLink(ev);
        if (url)
            Qt.openUrlExternally(url);
    }

    function meetingLink(ev) {
        const hay = [ev.url, ev.location, ev.description].join(" ");
        const urls = hay.match(/https?:\/\/[^\s"'<>\\]+/g) || [];
        const meeting = /meet\.google\.com|zoom\.us|teams\.microsoft\.com|teams\.live\.com|webex\.com|meet\.jit\.si|whereby\.com/;
        const clean = u => u.replace(/[),.;!?]+$/, "");
        for (const u of urls) {
            if (meeting.test(u))
                return clean(u);
        }
        return urls.length > 0 ? clean(urls[0]) : "";
    }

    function relLabel(ev, now) {
        const mins = Math.round((ev.start.getTime() - now.getTime()) / 60000);
        if (mins > 0)
            return mins < 60 ? mins + "m" : Math.floor(mins / 60) + "h";
        if (mins === 0)
            return "now";
        const ago = -mins;
        return ago < 60 ? ago + "m ago" : Math.floor(ago / 60) + "h ago";
    }

    function isOngoing(ev, now) {
        return ev.start.getTime() <= now.getTime();
    }

    function recompute() {
        const now = clock.date ?? new Date();
        const horizon = new Date(now.getTime() + lookaheadHours * 3600000);
        const all = [];
        for (const day = new Date(now.getFullYear(), now.getMonth(), now.getDate()); day <= horizon; day.setDate(day.getDate() + 1)) {
            for (const ev of CalendarService.getEventsForDate(day)) {
                if (ev.allDay || ev.isMultiDay)
                    continue;
                if (ev.end.getTime() <= now.getTime() || ev.start.getTime() > horizon.getTime())
                    continue;
                all.push(ev);
            }
        }
        all.sort((a, b) => a.start.getTime() - b.start.getTime());
        const list = all.filter(ev => isOngoing(ev, now));
        const upcoming = all.filter(ev => !isOngoing(ev, now));
        if (upcoming.length > 0) {
            const first = upcoming[0].start.getTime();
            for (const ev of upcoming) {
                if (ev.start.getTime() - first <= clusterMinutes * 60000)
                    list.push(ev);
            }
        }
        shownEvents = list;
        setVisibilityOverride(list.length > 0);
    }

    function refreshCalendar() {
        const now = new Date();
        CalendarService.loadEvents(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 7), new Date(now.getFullYear(), now.getMonth(), now.getDate() + 35));
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
        onDateChanged: root.recompute()
    }

    Connections {
        target: CalendarService

        function onEventsByDateChanged() {
            root.recompute();
        }
    }

    Timer {
        interval: 10 * 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshCalendar()
    }

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingS

            DankIcon {
                name: "event_upcoming"
                size: root.iconSize
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }

            Repeater {
                model: root.shownEvents

                Item {
                    id: hEntry

                    required property var modelData
                    readonly property color entryColor: root.isOngoing(modelData, clock.date) ? Theme.primary : Theme.surfaceText

                    anchors.verticalCenter: parent.verticalCenter
                    width: hRow.width
                    height: hRow.height

                    Row {
                        id: hRow

                        spacing: 0

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, root.maxTitlePx)
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            text: hEntry.modelData.title
                            font.pixelSize: Theme.fontSizeSmall
                            color: hEntry.entryColor
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: " · " + root.relLabel(hEntry.modelData, clock.date)
                            font.pixelSize: Theme.fontSizeSmall
                            color: hEntry.entryColor
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openEvent(hEntry.modelData)
                    }
                }
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS

            Repeater {
                model: root.shownEvents

                Item {
                    id: entry

                    required property var modelData
                    readonly property string labelText: root.relLabel(modelData, clock.date) + " · " + modelData.title

                    width: entryLabel.font.pixelSize + Theme.spacingXS * 2
                    height: Math.min(entryLabel.implicitWidth + Theme.spacingXS, root.maxTitlePx)

                    StyledText {
                        id: entryLabel

                        anchors.centerIn: parent
                        rotation: 90
                        width: entry.height
                        text: entry.labelText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall
                        color: root.isOngoing(entry.modelData, clock.date) ? Theme.primary : Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openEvent(entry.modelData)
                    }
                }
            }
        }
    }
}
