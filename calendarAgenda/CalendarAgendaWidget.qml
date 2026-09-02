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
    readonly property bool showAgo: cfg("showAgo", true)
    readonly property bool countdownOnly: cfg("countdownOnly", false)

    readonly property int countdownPx: Math.round(Theme.barTextSize(barThickness, barConfig?.fontScale, barConfig?.maximizeWidgetText) * 0.85)

    property var shownEvents: []

    onPluginDataChanged: recompute()
    onVariantDataChanged: recompute()
    onLookaheadHoursChanged: recompute()
    onClusterMinutesChanged: recompute()
    Component.onCompleted: recompute()

    function cfg(key, dflt) {
        if (variantData && variantData[key] !== undefined)
            return variantData[key];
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

    function countdownLabel(ev, now) {
        const mins = Math.round((ev.start.getTime() - now.getTime()) / 60000);
        if (mins === 0)
            return "now";
        const a = Math.abs(mins);
        return a < 60 ? a + "m" : Math.floor(a / 60) + "h";
    }

    function relLabel(ev, now) {
        const cd = countdownLabel(ev, now);
        if (cd !== "now" && showAgo && isOngoing(ev, now))
            return cd + " ago";
        return cd;
    }

    function isOngoing(ev, now) {
        return ev.start.getTime() <= now.getTime();
    }

    function chipColor(ongoing, hovered) {
        if (ongoing)
            return hovered ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary;
        return hovered ? Theme.withAlpha(Theme.primary, 0.18) : Theme.withAlpha(Theme.surfaceText, 0.08);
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
                    readonly property color fg: ongoing ? Theme.onPrimary : Theme.surfaceText

                    anchors.verticalCenter: parent.verticalCenter
                    width: hRow.width + Theme.spacingS * 2
                    height: Math.min(hRow.height + Theme.spacingXS * 2, root.widgetThickness - 2)
                    radius: Theme.cornerRadius
                    color: root.chipColor(ongoing, clickable && hArea.containsMouse)

                    Row {
                        id: hRow

                        anchors.centerIn: parent
                        spacing: 0

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.relLabel(hChip.modelData, clock.date)
                            font.pixelSize: Theme.fontSizeSmall
                            color: hChip.fg
                        }

                        StyledText {
                            visible: !root.countdownOnly
                            anchors.verticalCenter: parent.verticalCenter
                            text: " · "
                            font.pixelSize: Theme.fontSizeSmall
                            color: hChip.fg
                        }

                        StyledText {
                            visible: !root.countdownOnly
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
                    readonly property color fg: ongoing ? Theme.onPrimary : Theme.surfaceText
                    readonly property string cd: root.countdownLabel(modelData, clock.date)

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(cdText.implicitWidth, titleHolder.visible ? titleHolder.width : 0) + Theme.spacingXS * 2
                    height: vCol.implicitHeight + Theme.spacingS * 2
                    radius: Theme.cornerRadius
                    color: root.chipColor(ongoing, clickable && vArea.containsMouse)

                    Column {
                        id: vCol

                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        Column {
                            spacing: 2
                            anchors.horizontalCenter: parent.horizontalCenter

                            NumericText {
                                id: cdText

                                text: vChip.cd
                                font.pixelSize: root.countdownPx
                                color: vChip.fg
                                anchors.horizontalCenter: parent.horizontalCenter
                            }

                            StyledText {
                                visible: vChip.cd !== "now" && root.showAgo && vChip.ongoing
                                text: "ago"
                                font.pixelSize: Math.round(root.countdownPx * 0.85)
                                color: vChip.fg
                                opacity: 0.85
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }

                        Item {
                            id: titleHolder

                            visible: !root.countdownOnly
                            width: Math.ceil(vTitle.implicitHeight)
                            height: Math.min(vTitle.implicitWidth, root.maxTitlePx)
                            anchors.horizontalCenter: parent.horizontalCenter

                            StyledText {
                                id: vTitle

                                anchors.centerIn: parent
                                rotation: 90
                                width: titleHolder.height
                                text: vChip.modelData.title
                                wrapMode: Text.NoWrap
                                maximumLineCount: 1
                                elide: Text.ElideRight
                                font.pixelSize: Theme.fontSizeSmall
                                color: vChip.fg
                            }
                        }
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
