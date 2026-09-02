import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.Widgets

PluginComponent {
    id: root

    property string variantId: ""
    property var variantData: null

    readonly property int lookaheadHours: cfg("lookaheadHours", 12)
    readonly property int clusterMinutes: cfg("clusterMinutes", 15)
    readonly property int maxTitlePx: cfg("maxTitlePx", 180)

    property var shownEvents: []

    onPluginDataChanged: recompute()
    onVariantDataChanged: recompute()
    onLookaheadHoursChanged: recompute()
    onClusterMinutesChanged: recompute()
    Component.onCompleted: recompute()

    function cfg(key, dflt) {
        const v = variantData ? variantData[key] : undefined;
        if (v !== undefined)
            return v;
        const p = pluginData[key];
        return p !== undefined ? p : dflt;
    }

    function openLink(url) {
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

    function chipColor(ongoing, hovered) {
        if (hovered)
            return Theme.withAlpha(Theme.primary, 0.3);
        if (ongoing)
            return Theme.withAlpha(Theme.primary, 0.18);
        return Theme.withAlpha(Theme.surfaceText, 0.1);
    }

    function chipBorder(ongoing) {
        return Theme.withAlpha(ongoing ? Theme.primary : Theme.surfaceText, 0.35);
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
        shownEvents = list.map(ev => Object.assign({}, ev, {
                link: meetingLink(ev)
            }));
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

    Connections {
        target: root.pluginService

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId && root.variantId)
                root.variantData = root.pluginService.getPluginVariantData(root.pluginId, root.variantId);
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
            spacing: Theme.spacingXS

            DankIcon {
                name: "event_upcoming"
                size: root.iconSize
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }

            Repeater {
                model: root.shownEvents

                Rectangle {
                    id: hChip

                    required property var modelData
                    readonly property bool ongoing: root.isOngoing(modelData, clock.date)
                    readonly property bool clickable: modelData.link !== ""
                    readonly property color fg: ongoing ? Theme.primary : Theme.surfaceText

                    anchors.verticalCenter: parent.verticalCenter
                    width: hRow.width + Theme.spacingS * 2
                    height: Math.min(hRow.height + Theme.spacingXS * 2, root.widgetThickness - 2)
                    radius: height / 2
                    color: root.chipColor(ongoing, clickable && hArea.containsMouse)
                    border.width: 1
                    border.color: root.chipBorder(ongoing)

                    Row {
                        id: hRow

                        anchors.centerIn: parent
                        spacing: 0

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.relLabel(hChip.modelData, clock.date) + " · "
                            font.pixelSize: Theme.fontSizeSmall
                            color: hChip.fg
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, root.maxTitlePx)
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            text: hChip.modelData.title
                            font.pixelSize: Theme.fontSizeSmall
                            color: hChip.fg
                        }
                    }

                    MouseArea {
                        id: hArea

                        anchors.fill: parent
                        hoverEnabled: hChip.clickable
                        cursorShape: hChip.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.openLink(hChip.modelData.link)
                    }
                }
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS

            DankIcon {
                name: "event_upcoming"
                size: root.iconSize
                color: Theme.primary
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Repeater {
                model: root.shownEvents

                Rectangle {
                    id: vChip

                    required property var modelData
                    readonly property bool ongoing: root.isOngoing(modelData, clock.date)
                    readonly property bool clickable: modelData.link !== ""
                    readonly property string labelText: root.relLabel(modelData, clock.date) + " · " + modelData.title

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: vLabel.font.pixelSize + Theme.spacingS * 2
                    height: Math.min(vLabel.implicitWidth, root.maxTitlePx) + Theme.spacingS * 2
                    radius: width / 2
                    color: root.chipColor(ongoing, clickable && vArea.containsMouse)
                    border.width: 1
                    border.color: root.chipBorder(ongoing)

                    StyledText {
                        id: vLabel

                        anchors.centerIn: parent
                        rotation: 90
                        width: vChip.height - Theme.spacingS * 2
                        text: vChip.labelText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall
                        color: vChip.ongoing ? Theme.primary : Theme.surfaceText
                    }

                    MouseArea {
                        id: vArea

                        anchors.fill: parent
                        hoverEnabled: vChip.clickable
                        cursorShape: vChip.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.openLink(vChip.modelData.link)
                    }
                }
            }
        }
    }
}
