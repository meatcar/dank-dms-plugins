import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import "agenda.js" as Agenda

PluginComponent {
    id: root

    property string variantId: ""
    property var variantData: null

    readonly property int lookaheadHours: cfg("lookaheadHours", 12)
    readonly property int clusterMinutes: cfg("clusterMinutes", 15)
    readonly property int maxSectionPx: cfg("maxTitlePx", 180)
    readonly property bool showAgo: cfg("showAgo", true)
    readonly property bool countdownOnly: cfg("countdownOnly", false)
    readonly property string meetingKeywords: cfg("meetingKeywords", Agenda.DEFAULT_KEYWORDS)
    readonly property var keywordList: Agenda.parseKeywords(meetingKeywords)
    readonly property string browserCommand: cfg("browserCommand", "xdg-open")
    readonly property string hiddenDuplicateTitles: cfg("hiddenDuplicateTitles", "")
    readonly property string hiddenDuplicateUrlKeywords: cfg("hiddenDuplicateUrlKeywords", "")

    readonly property int countdownPx: Math.round(Theme.barTextSize(barThickness, barConfig?.fontScale, barConfig?.maximizeWidgetText) * 0.85)

    property var shownEvents: []
    property var agendaDays: []
    property var colorById: ({})
    property bool _recomputeQueued: false

    onPluginDataChanged: scheduleRecompute()
    onVariantDataChanged: scheduleRecompute()
    onLookaheadHoursChanged: scheduleRecompute()
    onClusterMinutesChanged: scheduleRecompute()
    onHiddenDuplicateTitlesChanged: scheduleRecompute()
    onHiddenDuplicateUrlKeywordsChanged: scheduleRecompute()
    onPluginServiceChanged: syncColors()
    Component.onCompleted: syncColors()

    function scheduleRecompute() {
        if (_recomputeQueued)
            return;
        _recomputeQueued = true;
        Qt.callLater(() => {
            _recomputeQueued = false;
            recompute();
        });
    }

    function syncColors() {
        colorById = pluginService ? pluginService.getGlobalVar(pluginId, "colorById", {}) : {};
        scheduleRecompute();
    }

    function cfg(key, dflt) {
        if (variantData && variantData[key] !== undefined)
            return variantData[key];
        const p = pluginData[key];
        return p !== undefined ? p : dflt;
    }

    function openLink(url) {
        if (url)
            Quickshell.execDetached(Agenda.browserArgs(browserCommand, url));
    }

    function linkInfo(ev) {
        return Agenda.findLink(ev, keywordList);
    }

    function withoutHiddenDuplicates(events, titles, urlKeywords) {
        const normalizedTitles = titles.map(value => String(value).trim().toLowerCase());
        const normalizedUrlKeywords = urlKeywords.map(value => String(value).trim().toLowerCase());
        const matches = ev => {
            const title = String(ev.title || "").trim().toLowerCase();
            if (normalizedTitles.includes(title))
                return true;
            const url = String(ev.url || "").toLowerCase();
            return normalizedUrlKeywords.some(value => url.includes(value));
        };

        const representedIntervals = {};
        for (const ev of events) {
            if (!matches(ev))
                representedIntervals[ev.start.getTime() + "_" + ev.end.getTime()] = true;
        }
        return events.filter(ev => !matches(ev) || !representedIntervals[ev.start.getTime() + "_" + ev.end.getTime()]);
    }

    function countdownParts(ev, now) {
        const mins = Math.round((ev.start.getTime() - now.getTime()) / 60000);
        if (mins === 0)
            return ["now"];

        const absoluteMinutes = Math.abs(mins);
        if (absoluteMinutes < 60)
            return [absoluteMinutes + "m"];

        const parts = [Math.floor(absoluteMinutes / 60) + "h"];
        const remainingMinutes = absoluteMinutes % 60;
        if (remainingMinutes > 0)
            parts.push(remainingMinutes + "m");
        return parts;
    }

    function relLabel(ev, now) {
        const cd = countdownParts(ev, now).join(" ");
        if (cd !== "now" && showAgo && isOngoing(ev, now))
            return cd + " ago";
        return cd;
    }

    function isOngoing(ev, now) {
        return ev.start.getTime() <= now.getTime();
    }

    function chipColor(ongoing, hovered) {
        const base = ongoing ? Qt.darker(Theme.primary, 1.25) : Theme.primary;
        return hovered ? Theme.withAlpha(base, 0.85) : base;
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
        const visible = withoutHiddenDuplicates(all, Agenda.parseKeywords(hiddenDuplicateTitles), Agenda.parseKeywords(hiddenDuplicateUrlKeywords));
        visible.sort((a, b) => a.start.getTime() - b.start.getTime());
        const list = visible.filter(ev => isOngoing(ev, now));
        const upcoming = visible.filter(ev => !isOngoing(ev, now));
        if (upcoming.length > 0) {
            const first = upcoming[0].start.getTime();
            for (const ev of upcoming) {
                if (ev.start.getTime() - first <= clusterMinutes * 60000)
                    list.push(ev);
            }
        }
        shownEvents = list.map(ev => Object.assign({}, ev, {
                link: linkInfo(ev).url
            }));

        const days = [];
        for (let off = 0; off < 2; off++) {
            const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + off);
            const evs = Agenda.agendaForDay(CalendarService.getEventsForDate(day), now);
            days.push({
                label: off === 0 ? "Today" : "Tomorrow",
                events: evs.map(ev => {
                    const info = linkInfo(ev);
                    return Object.assign({}, ev, {
                        link: info.url,
                        meeting: info.meeting,
                        time: Agenda.timeLabel(ev, SettingsData.use24HourClock),
                        calColor: colorById[ev.id] || ""
                    });
                })
            });
        }
        agendaDays = days;
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
        onDateChanged: root.scheduleRecompute()
    }

    Connections {
        target: CalendarService

        function onEventsByDateChanged() {
            root.scheduleRecompute();
        }
    }

    Connections {
        target: root.pluginService

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId && root.variantId)
                root.variantData = root.pluginService.getPluginVariantData(root.pluginId, root.variantId);
        }

        function onGlobalVarChanged(changedPluginId, varName) {
            if (changedPluginId === root.pluginId && varName === "colorById")
                root.syncColors();
        }
    }

    popoutWidth: 360
    popoutContent: Component {
        PopoutComponent {
            headerText: "Agenda"
            showCloseButton: true

            Repeater {
                model: root.agendaDays

                Column {
                    id: dayCol

                    readonly property var day: modelData

                    required property var modelData

                    width: parent.width
                    spacing: Theme.spacingXS
                    bottomPadding: Theme.spacingS

                    StyledText {
                        leftPadding: Theme.spacingS
                        text: dayCol.day.label
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceVariantText
                    }

                    StyledText {
                        visible: dayCol.day.events.length === 0
                        leftPadding: Theme.spacingS
                        text: "No events"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        opacity: 0.7
                    }

                    Repeater {
                        model: dayCol.day.events

                        Rectangle {
                            id: agendaRow

                            required property var modelData
                            readonly property bool clickable: modelData.link !== ""

                            width: parent.width
                            height: rowTitle.implicitHeight + Theme.spacingS * 2
                            radius: Theme.cornerRadius
                            color: agendaArea.containsMouse ? Theme.withAlpha(Theme.primary, 0.12) : "transparent"

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Theme.spacingS
                                spacing: Theme.spacingS

                                StyledText {
                                    id: rowTime

                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 96
                                    text: agendaRow.modelData.time
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                }

                                Rectangle {
                                    id: rowDot

                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: agendaRow.modelData.calColor !== "" ? agendaRow.modelData.calColor : Theme.withAlpha(Theme.surfaceVariantText, 0.4)
                                }

                                StyledText {
                                    id: rowTitle

                                    anchors.verticalCenter: parent.verticalCenter
                                    width: agendaRow.width - rowTime.width - rowDot.width - (rowLink.visible ? rowLink.width + Theme.spacingS : 0) - Theme.spacingS * 4
                                    text: agendaRow.modelData.title
                                    wrapMode: Text.NoWrap
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                DIcon {
                                    id: rowLink

                                    visible: agendaRow.clickable
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: agendaRow.modelData.meeting ? "videocam" : "open_in_new"
                                    size: Theme.fontSizeMedium + 2
                                    color: agendaRow.modelData.meeting ? Theme.primary : Theme.surfaceVariantText
                                }
                            }

                            MouseArea {
                                id: agendaArea

                                anchors.fill: parent
                                enabled: agendaRow.clickable
                                hoverEnabled: agendaRow.clickable
                                cursorShape: agendaRow.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.openLink(agendaRow.modelData.link)
                            }
                        }
                    }
                }
            }
        }
    }

    horizontalBarPill: Component {
        Item {
            implicitWidth: Math.min(hLayout.implicitWidth, root.maxSectionPx)
            implicitHeight: hLayout.implicitHeight

            RowLayout {
                id: hLayout

                anchors.fill: parent
                spacing: Theme.spacingXS

                DIcon {
                    name: root.shownEvents.length > 0 ? "event_upcoming" : "calendar_month"
                    size: root.iconSize
                    color: Theme.primary
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: root.iconSize
                    Layout.preferredHeight: root.iconSize
                }

                Repeater {
                    model: root.shownEvents

                    Rectangle {
                        id: hChip

                        required property var modelData
                        readonly property bool ongoing: root.isOngoing(modelData, clock.date)
                        readonly property bool clickable: modelData.link !== ""
                        readonly property color fg: Theme.onPrimary

                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: true
                        Layout.minimumWidth: Math.min(implicitWidth, Math.max(0, (hLayout.width - root.iconSize - hLayout.spacing * root.shownEvents.length) / root.shownEvents.length))
                        Layout.maximumWidth: implicitWidth
                        implicitWidth: hCountdown.implicitWidth + (hTitle.visible ? hTitle.implicitWidth + Theme.spacingXS : 0) + Theme.spacingS * 2
                        implicitHeight: Math.min(hRow.implicitHeight + Theme.spacingXS * 2, root.widgetThickness - 2)
                        radius: Theme.cornerRadius
                        color: root.chipColor(ongoing, clickable && hArea.containsMouse)

                        Row {
                            id: hRow

                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - Theme.spacingS * 2)
                            spacing: Theme.spacingXS

                            StyledText {
                                id: hCountdown

                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, hRow.width)
                                text: root.relLabel(hChip.modelData, clock.date)
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                font.pixelSize: Theme.fontSizeSmall
                                color: hChip.fg
                            }

                            StyledText {
                                id: hTitle

                                visible: !root.countdownOnly
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, hRow.width - hCountdown.width - hRow.spacing)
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
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hChip.clickable ? root.openLink(hChip.modelData.link) : root.triggerPopout()
                        }
                    }
                }
            }
        }
    }

    verticalBarPill: Component {
        Item {
            implicitWidth: vLayout.implicitWidth
            implicitHeight: Math.min(vLayout.implicitHeight, root.maxSectionPx)

            ColumnLayout {
                id: vLayout

                anchors.fill: parent
                spacing: Theme.spacingXS

                DIcon {
                    name: root.shownEvents.length > 0 ? "event_upcoming" : "calendar_month"
                    size: root.iconSize
                    color: Theme.primary
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: root.iconSize
                    Layout.preferredHeight: root.iconSize
                }

                Repeater {
                    model: root.shownEvents

                    Rectangle {
                        id: vChip

                        required property var modelData
                        readonly property bool ongoing: root.isOngoing(modelData, clock.date)
                        readonly property bool clickable: modelData.link !== ""
                        readonly property color fg: Theme.onPrimary
                        readonly property var cdParts: root.countdownParts(modelData, clock.date)

                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: true
                        Layout.minimumHeight: Math.min(implicitHeight, Math.max(0, (vLayout.height - root.iconSize - vLayout.spacing * root.shownEvents.length) / root.shownEvents.length))
                        Layout.maximumHeight: implicitHeight
                        implicitWidth: Math.max(countdownColumn.implicitWidth, titleHolder.visible ? titleHolder.width : 0) + Theme.spacingXS * 2
                        implicitHeight: countdownColumn.implicitHeight + (titleHolder.visible ? vTitle.implicitWidth + Theme.spacingXS : 0) + Theme.spacingS * 2
                        radius: Theme.cornerRadius
                        color: root.chipColor(ongoing, clickable && vArea.containsMouse)

                        Column {
                            id: vCol

                            anchors.centerIn: parent
                            height: Math.max(0, parent.height - Theme.spacingS * 2)
                            spacing: Theme.spacingXS

                            Column {
                                id: countdownColumn

                                spacing: 2
                                height: Math.min(implicitHeight, vCol.height)
                                clip: true
                                anchors.horizontalCenter: parent.horizontalCenter

                                NumericText {
                                    text: vChip.cdParts[0]
                                    font.pixelSize: root.countdownPx
                                    color: vChip.fg
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }

                                NumericText {
                                    visible: vChip.cdParts.length > 1
                                    text: visible ? vChip.cdParts[1] : ""
                                    font.pixelSize: root.countdownPx
                                    color: vChip.fg
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }

                                StyledText {
                                    visible: vChip.cdParts[0] !== "now" && root.showAgo && vChip.ongoing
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
                                height: Math.max(0, vCol.height - countdownColumn.height - vCol.spacing)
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
                            cursorShape: Qt.PointingHandCursor
                            onClicked: vChip.clickable ? root.openLink(vChip.modelData.link) : root.triggerPopout()
                        }
                    }
                }
            }
        }
    }
}
