import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets

ColumnLayout {
    id: root

    required property var daemon
    property string target: ""
    readonly property var targetThread: daemon?.followed.find(t => t.id === target) ?? null
    readonly property bool multiAccount: (daemon?.accounts.length ?? 0) > 1

    readonly property var stateIcons: ({
            "idle": "check_circle",
            "awaiting_approval": "front_hand",
            "error": "error",
            "starting": "schedule"
        })

    function stateColor(state) {
        switch (state) {
        case "awaiting_approval":
            return Theme.warning;
        case "error":
            return Theme.error;
        }
        return Theme.surfaceVariantText;
    }

    function submit() {
        if (daemon?.reply(target, field.text, steer.checked)) {
            field.text = "";
            steer.checked = false;
        }
    }

    spacing: Theme.spacingXS
    visible: list.count > 0 || (daemon?.threadError ?? "") !== ""

    StyledText {
        text: "Threads Puck started"
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        color: Theme.surfaceVariantText
    }

    StyledText {
        Layout.fillWidth: true
        visible: text !== ""
        text: root.daemon?.threadError ? "Can't follow threads: " + root.daemon.threadError : ""
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.Wrap
        color: Theme.error
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(count, 4) * 36
        clip: true
        interactive: count > 4
        model: root.daemon?.followed ?? []

        delegate: Rectangle {
            id: row

            required property var modelData
            readonly property bool selected: modelData.id === root.target

            width: ListView.view.width
            height: 36
            radius: Theme.cornerRadius
            color: selected ? Theme.surfaceContainerHighest : rowArea.containsMouse ? Theme.surfaceContainerHigh : "transparent"

            MouseArea {
                id: rowArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.daemon.openThread(row.modelData)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spacingS
                spacing: Theme.spacingS

                Item {
                    implicitWidth: Theme.iconSizeSmall
                    implicitHeight: Theme.iconSizeSmall

                    DSpinner {
                        anchors.centerIn: parent
                        visible: row.modelData.state === "working"
                        size: Theme.iconSizeSmall
                    }

                    DIcon {
                        anchors.centerIn: parent
                        visible: row.modelData.state !== "working"
                        name: root.stateIcons[row.modelData.state] ?? "help"
                        size: Theme.iconSizeSmall
                        color: root.stateColor(row.modelData.state)
                    }
                }

                Rectangle {
                    visible: root.multiAccount
                    width: 8
                    height: 8
                    radius: 4
                    color: row.modelData.color || Theme.primary
                }

                StyledText {
                    Layout.fillWidth: true
                    text: row.modelData.title || row.modelData.id
                    elide: Text.ElideRight
                    color: Theme.surfaceText
                }

                DIconButton {
                    iconName: "reply"
                    variant: row.selected ? "tonal" : "standard"
                    tooltipText: "Reply"
                    onClicked: {
                        root.target = row.selected ? "" : row.modelData.id;
                        if (root.target)
                            field.forceActiveFocus();
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.targetThread !== null
        spacing: Theme.spacingXS

        DTextField {
            id: field

            Layout.fillWidth: true
            placeholderText: (steer.checked ? "Steer " : "Reply to ") + (root.targetThread?.title || "thread")
            onAccepted: root.submit()
            Keys.onEscapePressed: root.target = ""
        }

        DIconButton {
            id: steer

            iconName: "bolt"
            checkable: true
            tooltipText: "Steer: deliver into the running turn instead of queuing"
        }

        DIconButton {
            iconName: "send"
            variant: "tonal"
            enabled: field.text.trim() !== ""
            onClicked: root.submit()
        }
    }
}
