import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Services

PluginComponent {
    id: root

    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null
    readonly property bool multiAccount: (daemon?.accounts.length ?? 0) > 1

    pillIcon: "smart_toy"
    pillText: daemon?.busy ? "…" : ""
    pillActive: daemon?.busy ?? false
    pillIconColor: multiAccount ? daemon.accountColor : pillActive ? Theme.primary : Theme.surfaceText
    pillRightClickAction: () => {
        if (daemon)
            daemon.quickOpen = true;
    }

    ccWidgetIcon: "smart_toy"
    ccWidgetPrimaryText: "Puck"
    ccWidgetSecondaryText: daemon?.busy ? "Thinking…" : daemon?.lastReply?.text.split("\n")[0] ?? "Ask anything"
    ccWidgetIsActive: daemon?.busy ?? false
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
