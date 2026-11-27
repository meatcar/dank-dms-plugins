import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services

DashTabComponent {
    id: root

    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null

    implicitHeight: 460
    focusTarget: chat
    menuActions: [
        {
            "label": "New conversation",
            "iconName": "edit_square",
            "enabled": (root.daemon?.messages.length ?? 0) > 0,
            "action": () => root.daemon.newChat()
        }
    ]

    ChatView {
        id: chat

        anchors.fill: parent
        anchors.margins: Theme.spacingL
        daemon: root.daemon
        owner: "dash"
    }

    onLiveChanged: {
        if (live)
            chat.focusInput();
    }
}
