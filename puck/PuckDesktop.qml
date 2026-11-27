import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services

DesktopPluginComponent {
    id: root

    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null

    minWidth: 280
    minHeight: 220

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius * 2
        color: Theme.withAlpha(Theme.surfaceContainer, (root.pluginData.backgroundOpacity ?? 85) / 100)
    }

    ChatView {
        anchors.fill: parent
        anchors.margins: Theme.spacingM
        daemon: root.daemon
        owner: "desktop"
        maxMessages: 6
    }
}
