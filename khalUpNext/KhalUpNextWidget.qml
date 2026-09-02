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

    readonly property string screenName: parentScreen?.name ?? ""
    readonly property var screenData: screenName ? (pluginData["screen_" + screenName] ?? null) : null

    readonly property int lookaheadHours: cfg("lookaheadHours", 12)
    readonly property int clusterMinutes: cfg("clusterMinutes", 15)
    readonly property int maxTitlePx: cfg("maxTitlePx", 180)

    property var shownEvents: []

    popoutWidth: 340
    popoutHeight: 330

    onPluginDataChanged: recompute()
    onVariantDataChanged: recompute()
    onLookaheadHoursChanged: recompute()
    onClusterMinutesChanged: recompute()
    Component.onCompleted: recompute()

    function cfg(key, dflt) {
        if (variantData && variantData[key] !== undefined)
            return variantData[key];
        if (screenData && screenData[key] !== undefined)
            return screenData[key];
        const p = pluginData[key];
        return p !== undefined ? p : dflt;
    }

    function saveInstanceSetting(key, value) {
        if (!pluginService)
            return;
        if (variantId) {
            const patch = {};
            patch[key] = value;
            pluginService.updatePluginVariant(pluginId, variantId, patch);
            return;
        }
        if (screenName) {
            const data = Object.assign({}, screenData ?? {});
            data[key] = value;
            pluginService.savePluginData(pluginId, "screen_" + screenName, data);
            return;
        }
        pluginService.savePluginData(pluginId, key, value);
    }

    function clearScreenOverride() {
        if (pluginService && screenName)
            pluginService.savePluginData(pluginId, "screen_" + screenName, null);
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

    popoutContent: Component {
        PopoutComponent {
            headerText: "Khal Up Next"
            detailsText: root.variantId ? "Variant · " + (root.variantData?.name ?? root.variantId) : (root.screenName ? "This screen · " + root.screenName : "Defaults")

            Column {
                width: parent.width
                topPadding: Theme.spacingM
                spacing: Theme.spacingM

                Repeater {
                    model: [
                        {
                            key: "lookaheadHours",
                            label: "Lookahead",
                            unit: "h",
                            min: 1,
                            max: 24,
                            current: root.lookaheadHours
                        },
                        {
                            key: "clusterMinutes",
                            label: "Group window",
                            unit: "m",
                            min: 5,
                            max: 60,
                            current: root.clusterMinutes
                        },
                        {
                            key: "maxTitlePx",
                            label: "Max label length",
                            unit: "px",
                            min: 60,
                            max: 400,
                            current: root.maxTitlePx
                        }
                    ]

                    Column {
                        id: settingRow

                        required property var modelData

                        width: parent.width
                        spacing: Theme.spacingXS

                        StyledText {
                            x: Theme.spacingS
                            text: settingRow.modelData.label
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }

                        DankSlider {
                            id: settingSlider

                            x: Theme.spacingS
                            width: parent.width - Theme.spacingS * 2
                            value: settingRow.modelData.current
                            minimum: settingRow.modelData.min
                            maximum: settingRow.modelData.max
                            unit: settingRow.modelData.unit
                            onSliderValueChanged: newValue => {
                                if (!isDragging)
                                    root.saveInstanceSetting(settingRow.modelData.key, newValue);
                            }
                            onSliderDragFinished: finalValue => root.saveInstanceSetting(settingRow.modelData.key, finalValue)
                        }
                    }
                }

                DankButton {
                    x: Theme.spacingS
                    visible: !root.variantId && root.screenData !== null
                    text: "Reset to defaults"
                    iconName: "restart_alt"
                    onClicked: root.clearScreenOverride()
                }
            }
        }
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
                    radius: Theme.cornerRadius
                    color: root.chipColor(ongoing, clickable && vArea.containsMouse)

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
                        color: vChip.ongoing ? Theme.onPrimary : Theme.surfaceText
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
