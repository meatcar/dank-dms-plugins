import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets

PluginSettings {
    id: root

    readonly property string ampUrl: String(PluginService.loadPluginData(pluginId, "ampUrl", "") || "https://ampcode.com").replace(/\/+$/, "")

    pluginId: "duxAmp"

    component Section: Column {
        id: section

        property string title
        property bool collapsible: false
        property bool expandedByDefault: true
        // NOTE: DMS reloads launcher plugins, and so this page, on every settings save
        readonly property string stateKey: "settingsExpanded." + title
        property bool expanded: !collapsible || PluginService.loadPluginState(root.pluginId, stateKey, expandedByDefault)
        default property alias rows: group.content

        width: parent?.width ?? 0

        SettingsSectionLabel {
            text: section.title
            collapsible: section.collapsible
            expanded: section.expanded
            onToggleRequested: {
                section.expanded = !section.expanded;
                PluginService.savePluginState(root.pluginId, section.stateKey, section.expanded);
            }
        }

        SettingsGroup {
            id: group

            visible: section.expanded
            slotColor: SettingsMetrics.controlColor
        }
    }

    Section {
        title: "Sign-in and tokens"

        SettingsRow {
            iconName: "login"
            iconBox: true
            title: "Puck"
            subtitle: "Nothing to paste. Your first message opens Amp's sign-in page, for the account your browser is signed in to."
        }

        SettingsLinkRow {
            iconName: "list"
            iconBox: true
            title: "Thread list · optional"
            subtitle: "An access token from Amp Settings → Security lets :amp list threads of an account other than the one amp login signed in to."
            url: root.ampUrl + "/settings/security#access-token"
        }

        SettingsLinkRow {
            iconName: "forum"
            iconBox: true
            title: "Follow threads · optional"
            subtitle: "A personal access token from Amp Settings → Access Tokens lets Puck follow and answer the threads it starts. Scopes: amp.api:threads:write, amp.api:threads.meta:read, amp.api:threads.contents:read."
            url: root.ampUrl + "/settings/access-tokens"
        }

        SettingsRow {
            iconName: "key"
            iconBox: true
            title: "Keep tokens in your keyring"
            subtitle: "Token fields take a command that prints the token. Store it once with the first command, then use the second as the token command. 1Password works too: op read op://vault/item/credential."
        }

        CopyRow {
            title: "Store a token"
            command: "secret-tool store --label='Amp token' service ampcode.com kind pat"
        }

        CopyRow {
            title: "Token command"
            command: "secret-tool lookup service ampcode.com kind pat"
        }
    }

    AccountsSetting {
        ampUrl: root.ampUrl
    }

    Section {
        title: "Puck"

        SettingsToggleRow {
            text: "Notify on replies"
            description: "When Puck answers a message from the launcher, IPC, or a closed window, and when a thread Puck started finishes or needs you"
            checked: PluginService.loadPluginData(root.pluginId, "notify", true) !== false
            onToggled: on => PluginService.savePluginData(root.pluginId, "notify", on)
        }
    }

    Section {
        title: "Shortcuts"
        collapsible: true

        SettingsRow {
            subtitle: "Bind these commands in your compositor. Click one to copy it."
        }

        CopyRow {
            title: "Quick ask"
            command: "dms ipc call duxAmp quick"
        }

        CopyRow {
            title: "Next account"
            command: "dms ipc call duxAmp nextAccount"
        }

        CopyRow {
            title: "Chat popout"
            command: "dms ipc call widget toggle duxAmp"
        }

        CopyRow {
            title: "Dash tab"
            command: "dms ipc call dash open plugin_duxAmp"
        }

        CopyRow {
            title: "Launcher"
            command: "dms ipc call launcher openQuery ':amp '"
        }
    }

    Section {
        title: "Advanced"
        collapsible: true
        expandedByDefault: false

        TextRow {
            key: "pythonCommand"
            fallback: "python3"
            text: "Python"
            description: "Runs puck_bridge.py"
        }

        TextRow {
            key: "ampCommand"
            fallback: "amp"
            text: "Amp CLI"
            description: "Lists threads in the launcher"
        }

        TextRow {
            key: "openCommand"
            fallback: "xdg-open"
            text: "Open command"
            description: "Opens a thread; gets its URL as the last argument"
        }

        TextRow {
            key: "ampUrl"
            fallback: "https://ampcode.com"
            text: "Amp URL"
        }

        TextRow {
            key: "clientId"
            text: "OAuth client ID"
            description: "Client ID metadata document URL for Puck sign-in. Empty: Amp CLI's client"
            placeholderText: "https://ampcode.com/oauth/cli-client-metadata.json"
        }

        TextRow {
            key: "mcpUrl"
            text: "MCP endpoint"
            placeholderText: "https://ampcode.com/mcp"
        }
    }
}
