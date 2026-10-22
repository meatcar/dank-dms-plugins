import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Modules.Plugins
import qs.DCommon.Widgets
import "agenda.js" as Agenda

PluginComponent {
    id: root

    property string variantId: ""
    property var variantData: null

    readonly property int maxSectionPx: cfg("maxTitlePx", 180)
    readonly property bool showAgo: cfg("showAgo", true)
    readonly property bool countdownOnly: cfg("countdownOnly", false)
    readonly property var shownEvents: agendaEvents.upcoming
    readonly property bool idleHidden: cfg("hideWhenIdle", false) && shownEvents.length === 0
    readonly property bool inDock: surfaceContext?.kind === "dock"
    property string panelView: cfg("defaultView", "agenda")

    readonly property int countdownPx: Math.round(Theme.barTextSize(barThickness, barConfig?.fontScale, barConfig?.maximizeWidgetText) * 0.85)

    onIdleHiddenChanged: setVisibilityOverride(!idleHidden)
    Component.onCompleted: setVisibilityOverride(!idleHidden)

    function cfg(key, dflt) {
        return agendaEvents.setting(key, dflt);
    }

    function openAgenda() {
        panelView = "agenda";
        if (!interactionActive)
            triggerPopout();
    }

    function chipColor(ongoing, hovered) {
        const base = ongoing ? Qt.darker(Theme.primary, 1.25) : Theme.primary;
        return hovered ? Theme.withAlpha(base, 0.85) : base;
    }

    AgendaEvents {
        id: agendaEvents
        config: Object.assign({}, root.pluginData, root.variantData || {})
    }

    Connections {
        target: root.pluginService

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId && root.variantId)
                root.variantData = root.pluginService.getPluginVariantData(root.pluginId, root.variantId);
        }
    }

    pillRightClickAction: () => openAgenda()
    ccWidgetIcon: "calendar_month"
    ccWidgetPrimaryText: "Calendar Agenda"
    ccWidgetSecondaryText: shownEvents.length ? shownEvents[0].title : "No upcoming events"
    ccWidgetIsActive: shownEvents.length > 0
    ccWidgetIsToggle: false
    ccDetailHeight: 420
    ccDetailContent: Component {
        AgendaPanel {
            anchors.fill: parent
            showTitle: false
            events: agendaEvents
            view: root.panelView
            onViewSelected: view => root.panelView = view
        }
    }

    popoutWidth: 400
    popoutContent: Component {
        PopoutComponent {
            AgendaPanel {
                width: parent.width
                height: implicitHeight
                events: agendaEvents
                view: root.panelView
                onViewSelected: view => root.panelView = view
            }
        }
    }

    horizontalBarPill: Component {
        Item {
            implicitWidth: Math.min(hLayout.implicitWidth, root.inDock ? Math.max(root.maxSectionPx, 520) : root.maxSectionPx)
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
                        readonly property bool ongoing: modelData.start <= agendaEvents.now
                        readonly property bool clickable: modelData.link !== ""
                        readonly property color fg: Theme.onPrimary
                        readonly property real innerWidth: Math.max(0, width - Theme.spacingS * 2)
                        readonly property real titleRoom: root.inDock ? innerWidth : Math.max(0, innerWidth - hCountdown.width - Theme.spacingXS)
                        readonly property bool titleFits: shownTitle.elidedText !== "…"

                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: true
                        Layout.minimumWidth: Math.min(implicitWidth, Math.max(0, (hLayout.width - root.iconSize - hLayout.spacing * root.shownEvents.length) / root.shownEvents.length))
                        Layout.maximumWidth: implicitWidth
                        implicitWidth: (root.inDock ? Math.max(Math.ceil(longCountdown.advanceWidth), hTitle.visible ? Math.ceil(hTitle.implicitWidth) : 0) : hCountdown.implicitWidth + (hTitle.visible ? hTitle.implicitWidth + Theme.spacingXS : 0)) + Theme.spacingS * 2
                        implicitHeight: Math.min(hRow.implicitHeight + Theme.spacingXS * 2, root.widgetThickness - 2)
                        radius: Theme.cornerRadius
                        color: root.chipColor(ongoing, clickable && hArea.containsMouse)

                        Grid {
                            id: hRow

                            anchors.centerIn: parent
                            columns: root.inDock ? 1 : 2
                            columnSpacing: hChip.titleFits ? Theme.spacingXS : 0
                            rowSpacing: 2

                            StyledText {
                                id: hCountdown

                                width: root.inDock ? hChip.innerWidth : Math.min(implicitWidth, hChip.innerWidth)
                                text: root.inDock && longCountdown.advanceWidth <= hChip.innerWidth ? longCountdown.text : (root.inDock && shortCountdown.advanceWidth <= hChip.innerWidth ? shortCountdown.text : agendaEvents.relativeLabel(hChip.modelData))
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                font.pixelSize: Theme.fontSizeSmall
                                color: hChip.fg

                                TextMetrics {
                                    id: longCountdown
                                    font: hCountdown.font
                                    text: agendaEvents.relativeLabel(hChip.modelData, "long")
                                }

                                TextMetrics {
                                    id: shortCountdown
                                    font: hCountdown.font
                                    text: agendaEvents.relativeLabel(hChip.modelData, "short")
                                }
                            }

                            StyledText {
                                id: hTitle

                                visible: !root.countdownOnly
                                opacity: hChip.titleFits ? 1 : 0
                                width: hChip.titleFits ? hChip.titleRoom : 0
                                wrapMode: Text.NoWrap
                                maximumLineCount: 1
                                elide: Text.ElideRight
                                text: hChip.modelData.title
                                font.pixelSize: root.inDock ? Theme.fontSizeMedium : Theme.fontSizeSmall
                                color: hChip.fg

                                TextMetrics {
                                    id: shownTitle
                                    font: hTitle.font
                                    text: hTitle.text
                                    elide: Text.ElideRight
                                    elideWidth: hChip.titleRoom
                                }
                            }
                        }

                        MouseArea {
                            id: hArea

                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            hoverEnabled: hChip.clickable
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.openAgenda();
                                else if (hChip.clickable)
                                    agendaEvents.openLink(hChip.modelData.link);
                                else
                                    root.triggerPopout();
                            }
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
                        readonly property bool ongoing: modelData.start <= agendaEvents.now
                        readonly property bool clickable: modelData.link !== ""
                        readonly property color fg: Theme.onPrimary
                        readonly property var cdParts: Agenda.countdownParts(modelData, agendaEvents.now)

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
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            hoverEnabled: vChip.clickable
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.openAgenda();
                                else if (vChip.clickable)
                                    agendaEvents.openLink(vChip.modelData.link);
                                else
                                    root.triggerPopout();
                            }
                        }
                    }
                }
            }
        }
    }
}
