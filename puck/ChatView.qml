import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets

ColumnLayout {
    id: root

    required property var daemon
    required property string owner
    property int maxMessages: 0
    property string placeholder: "Message Puck"
    property string emptyHint: "Ask Puck anything"
    property bool autoFocus: false

    readonly property var shown: {
        const all = daemon?.messages ?? [];
        return maxMessages > 0 ? all.slice(-maxMessages) : all;
    }

    function focusInput() {
        field.forceActiveFocus();
    }

    function submit() {
        if (daemon?.ask(field.text, owner))
            field.text = "";
    }

    readonly property bool multiAccount: (daemon?.accounts.length ?? 0) > 1
    readonly property color accent: daemon?.accountColor ?? Theme.primary

    spacing: Theme.spacingS
    Window.onActiveChanged: {
        if (autoFocus && Window.active)
            focusInput();
    }

    Flow {
        Layout.fillWidth: true
        visible: root.multiAccount
        spacing: Theme.spacingXS

        Repeater {
            model: root.daemon?.accounts ?? []

            Rectangle {
                id: chip

                required property var modelData
                required property int index
                readonly property bool current: modelData.id === root.daemon?.account?.id
                readonly property color tint: modelData.color || Theme.primary

                width: chipRow.implicitWidth + Theme.spacingM * 2
                height: 28
                radius: height / 2
                color: current ? Theme.withAlpha(tint, 0.22) : "transparent"
                border.width: 1
                border.color: current ? tint : Theme.outlineVariant

                Row {
                    id: chipRow

                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10
                        height: 10
                        radius: 5
                        color: chip.tint
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData.name
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: chip.current ? Font.Medium : Font.Normal
                        color: chip.current ? Theme.surfaceText : Theme.surfaceVariantText
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.daemon.setAccount(chip.modelData.id);
                        root.focusInput();
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.daemon?.authState === "signedOut" || root.daemon?.authState === "signingIn"
        implicitHeight: signInRow.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        RowLayout {
            id: signInRow

            anchors.fill: parent
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            DIcon {
                name: "key"
                size: Theme.iconSize
                color: Theme.primary
            }

            StyledText {
                Layout.fillWidth: true
                text: (root.daemon?.authState === "signingIn" ? "Finish signing in to Amp in your browser…" : "Sign in to Amp to talk to Puck") + (root.multiAccount ? " (" + root.daemon.account.name + ")" : "")
                wrapMode: Text.Wrap
                color: Theme.surfaceText
            }

            DButton {
                visible: root.daemon?.authState === "signedOut"
                text: "Sign in"
                onClicked: root.daemon.login()
            }
        }
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: count > 0 ? contentHeight : 40
        visible: count > 0 || root.emptyHint !== ""
        clip: true
        spacing: Theme.spacingS
        model: root.shown
        onCountChanged: Qt.callLater(positionViewAtEnd)
        onHeightChanged: positionViewAtEnd()

        delegate: Item {
            id: msg

            required property var modelData
            readonly property bool mine: modelData.role === "user"

            width: ListView.view.width
            height: bubble.height

            Rectangle {
                id: bubble

                anchors.right: msg.mine ? parent.right : undefined
                anchors.left: msg.mine ? undefined : parent.left
                width: body.width + Theme.spacingM * 2
                height: body.height + Theme.spacingS * 2
                radius: Theme.cornerRadius
                color: msg.mine ? Theme.primaryContainer : msg.modelData.role === "error" ? Theme.errorContainer : Theme.surfaceContainerHigh

                StyledText {
                    id: body

                    x: Theme.spacingM
                    y: Theme.spacingS
                    width: Math.min(implicitWidth, msg.width * 0.85 - Theme.spacingM * 2)
                    text: msg.modelData.text
                    textFormat: msg.modelData.role === "puck" ? Text.MarkdownText : Text.PlainText
                    wrapMode: Text.Wrap
                    color: msg.mine ? Theme.onPrimaryContainer : msg.modelData.role === "error" ? Theme.onErrorContainer : Theme.surfaceText
                }
            }
        }

        StyledText {
            anchors.centerIn: parent
            visible: list.count === 0
            text: root.emptyHint
            color: Theme.surfaceVariantText
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.daemon?.thinking ?? false
        spacing: Theme.spacingS

        DSpinner {
            size: 16
        }

        StyledText {
            text: root.daemon?.queuedHere ? "Puck is thinking… (" + root.daemon.queuedHere + " queued)" : "Puck is thinking…"
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spacingXS

        DTextField {
            id: field

            Layout.fillWidth: true
            placeholderText: root.multiAccount ? root.placeholder + " as " + root.daemon.account.name : root.placeholder
            focusedBorderColor: root.accent
            onAccepted: root.submit()
            Keys.onPressed: event => {
                if (root.multiAccount && event.key === Qt.Key_Tab && event.modifiers & Qt.ControlModifier) {
                    root.daemon.cycleAccount(1);
                    event.accepted = true;
                } else if (root.multiAccount && event.key === Qt.Key_Backtab && event.modifiers & Qt.ControlModifier) {
                    root.daemon.cycleAccount(-1);
                    event.accepted = true;
                }
            }
        }

        DIconButton {
            iconName: "send"
            variant: "tonal"
            containerColor: Theme.withAlpha(root.accent, 0.25)
            contentColor: root.accent
            enabled: field.text.trim() !== ""
            onClicked: root.submit()
        }
    }
}
