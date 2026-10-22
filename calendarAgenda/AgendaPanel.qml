import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.Common
import qs.DCommon.Widgets

Item {
    id: root

    required property var events
    property string view: "agenda"
    property bool showTitle: true

    signal viewSelected(string view)

    implicitWidth: 380
    implicitHeight: Math.min(520, (showTitle ? heading.implicitHeight : 0) + tabs.implicitHeight + list.contentHeight + Theme.spacingM * 2)

    readonly property var rows: {
        if (view === "upcoming") {
            if (events.upcoming.length === 0)
                return [
                    {
                        kind: "empty",
                        title: "No upcoming events",
                        detail: "Within the next " + events.lookaheadHours + " hours"
                    }
                ];
            return events.upcoming.map(ev => Object.assign({
                    kind: "event"
                }, ev));
        }
        const result = [];
        for (const day of events.days) {
            result.push({
                kind: "heading",
                title: day.label
            });
            if (day.events.length === 0)
                result.push({
                    kind: "empty",
                    title: "No events",
                    detail: ""
                });
            for (const ev of day.events)
                result.push(Object.assign({
                    kind: "event"
                }, ev));
        }
        return result;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.spacingS

        StyledText {
            id: heading
            visible: root.showTitle
            Layout.fillWidth: true
            text: "Calendar Agenda"
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.Medium
            color: Theme.surfaceText
        }

        DTabBar {
            id: tabs
            Layout.fillWidth: true
            model: [
                {
                    text: "Upcoming"
                },
                {
                    text: "Agenda"
                }
            ]
            showIcons: false
            tabHeight: Theme.buttonHeightS
            currentIndex: root.view === "upcoming" ? 0 : 1
            onTabClicked: index => root.viewSelected(index === 0 ? "upcoming" : "agenda")
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Theme.spacingXS
            model: root.rows
            boundsBehavior: Flickable.StopAtBounds

            delegate: StyledButton {
                id: row

                required property var modelData
                readonly property bool eventRow: modelData.kind === "event"
                readonly property bool clickable: eventRow && !!modelData.link

                width: list.width
                height: eventRow ? Math.max(58, rowContent.implicitHeight + Theme.spacingS * 2) : (modelData.kind === "heading" ? 32 : 68)
                enabled: clickable
                focusPolicy: clickable ? Qt.StrongFocus : Qt.NoFocus
                Accessible.role: clickable ? Accessible.Link : Accessible.StaticText
                Accessible.name: modelData.title + (eventRow ? ", " + modelData.time : "")
                color: clickable && (hovered || activeFocus) ? Theme.withAlpha(Theme.primary, 0.12) : "transparent"
                onClicked: {
                    if (clickable)
                        root.events.openLink(modelData.link);
                }

                contentItem: RowLayout {
                    id: rowContent
                    spacing: Theme.spacingS

                    Rectangle {
                        visible: row.eventRow
                        Layout.preferredWidth: 3
                        Layout.fillHeight: true
                        radius: 2
                        color: row.modelData.calColor || Theme.primary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        StyledText {
                            Layout.fillWidth: true
                            text: row.modelData.title
                            color: row.modelData.kind === "heading" ? Theme.primary : Theme.surfaceText
                            font.pixelSize: row.eventRow ? Theme.fontSizeMedium : Theme.fontSizeSmall
                            font.weight: row.modelData.kind === "empty" ? Font.Normal : Font.Medium
                            elide: Text.ElideRight
                        }

                        StyledText {
                            visible: row.modelData.kind !== "heading"
                            Layout.fillWidth: true
                            text: row.eventRow ? row.modelData.time : (row.modelData.detail || "")
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                        }
                    }

                    StyledText {
                        id: countdown
                        visible: row.eventRow && root.view === "upcoming"
                        Layout.preferredWidth: Math.min(Math.ceil(longCountdown.advanceWidth), Math.floor(list.width * 0.4))
                        text: longCountdown.advanceWidth <= width ? longCountdown.text : (shortCountdown.advanceWidth <= width ? shortCountdown.text : (visible ? root.events.relativeLabel(row.modelData) : ""))
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.primary
                        elide: Text.ElideRight

                        TextMetrics {
                            id: longCountdown
                            font: countdown.font
                            text: countdown.visible ? root.events.relativeLabel(row.modelData, "long") : ""
                        }

                        TextMetrics {
                            id: shortCountdown
                            font: countdown.font
                            text: countdown.visible ? root.events.relativeLabel(row.modelData, "short") : ""
                        }
                    }

                    DIcon {
                        visible: row.clickable
                        name: row.modelData.meeting ? "videocam" : "open_in_new"
                        size: Theme.iconSizeSmall
                        color: Theme.primary
                    }
                }
            }

            ScrollBar.vertical: DScrollbar {
                targetFlickable: list
            }
        }
    }
}
