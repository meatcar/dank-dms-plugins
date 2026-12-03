import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Services

PluginComponent {
    id: root

    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null
    readonly property bool multiAccount: (daemon?.accounts.length ?? 0) > 1
    readonly property bool busy: daemon?.busy ?? false
    readonly property bool active: busy || !!daemon?.working
    readonly property string label: busy ? "…" : daemon?.working ? String(daemon.working) : ""
    readonly property color iconColor: multiAccount ? daemon.accountColor : active ? Theme.primary : Theme.surfaceText

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            DIcon {
                name: "smart_toy"
                size: root.iconSize
                color: root.iconColor
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                visible: root.label !== ""
                text: root.label
                font.pixelSize: root.textSize
                font.weight: Font.Medium
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    verticalBarPill: Component {
        DIcon {
            name: "smart_toy"
            size: root.iconSize
            color: root.iconColor
        }
    }

    pillRightClickAction: () => {
        if (daemon)
            daemon.quickOpen = true;
    }

    ccWidgetIcon: "smart_toy"
    ccWidgetPrimaryText: "Puck"
    ccWidgetSecondaryText: busy ? "Thinking…" : daemon?.lastReply?.text.split("\n")[0] ?? "Ask anything"
    ccWidgetIsActive: busy
    ccWidgetIsToggle: false
    onCcWidgetToggled: {
        if (daemon)
            daemon.quickOpen = true;
    }

    popoutWidth: 440
    popoutHeight: 560
    popoutContent: Component {
        PopoutComponent {
            id: popout

            headerText: root.multiAccount ? "Puck · " + root.daemon.account.name : "Puck"
            showCloseButton: true
            headerActions: Component {
                DIconButton {
                    iconName: "edit_square"
                    tooltipText: "New conversation"
                    onClicked: root.daemon?.newChat()
                }
            }

            ChatView {
                width: parent.width
                height: root.popoutHeight - popout.headerHeight - Theme.spacingXL * 2
                daemon: root.daemon
                owner: "bar"
                autoFocus: true
            }
        }
    }
}
