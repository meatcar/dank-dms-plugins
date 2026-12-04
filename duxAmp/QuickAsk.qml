import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common

PanelWindow {
    id: win

    required property var daemon

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: Theme.withAlpha("black", 0.35)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "dms:plugin:duxAmp-quick"

    MouseArea {
        anchors.fill: parent
        onClicked: win.daemon.quickOpen = false
    }

    Rectangle {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.18
        width: Math.min(680, parent.width - Theme.spacingXL * 2)
        height: Math.min(parent.height * 0.6, chat.implicitHeight + Theme.spacingL * 2)
        radius: Theme.cornerRadius * 2
        color: Theme.surfaceContainer
        border.color: win.daemon.accounts.length > 1 ? win.daemon.accountColor : Theme.outlineVariant
        border.width: win.daemon.accounts.length > 1 ? 2 : 1

        Behavior on height {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        ChatView {
            id: chat

            anchors.fill: parent
            anchors.margins: Theme.spacingL
            daemon: win.daemon
            owner: "quick"
            maxMessages: 2
            emptyHint: ""
            placeholder: "Ask Puck… (Enter to send, Esc to close)"
            Component.onCompleted: focusInput()
            Keys.onEscapePressed: win.daemon.quickOpen = false
        }
    }
}
