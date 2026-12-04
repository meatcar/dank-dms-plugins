import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

SettingsRow {
    id: root

    required property string command

    subtitle: command
    clickable: true
    onClicked: {
        Quickshell.clipboardText = command;
        ToastService.showInfo("Copied", command);
    }

    DIcon {
        anchors.verticalCenter: parent.verticalCenter
        name: "content_copy"
        size: Theme.iconSize
        color: root.supportingContentColor
    }
}
