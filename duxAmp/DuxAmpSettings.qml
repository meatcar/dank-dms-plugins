import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "duxAmp"

    AccountsSetting {}

    StyledText {
        width: parent.width
        topPadding: Theme.spacingM
        text: "Puck"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StringSetting {
        settingKey: "apiTokenCommand"
        label: "Threads API token command"
        description: "With no accounts above: prints a personal access token so Puck can follow and answer the threads it starts"
        placeholder: "secret-tool lookup service ampcode.com kind pat"
    }

    ToggleSetting {
        settingKey: "notify"
        label: "Notify on replies"
        description: "Send a notification when Puck answers a message from the launcher, IPC, or a closed window, and when a thread Puck started finishes or needs you"
        defaultValue: true
    }

    StringSetting {
        settingKey: "pythonCommand"
        label: "Python"
        description: "Interpreter that runs puck_bridge.py"
        placeholder: "python3"
        defaultValue: "python3"
    }

    StringSetting {
        settingKey: "clientId"
        label: "OAuth client ID"
        description: "Client ID metadata document URL. Empty uses Amp's CLI client"
        placeholder: "https://ampcode.com/oauth/cli-client-metadata.json"
    }

    StringSetting {
        settingKey: "mcpUrl"
        label: "MCP endpoint"
        placeholder: "https://ampcode.com/mcp"
    }

    StyledText {
        width: parent.width
        topPadding: Theme.spacingM
        text: "Thread list"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StringSetting {
        settingKey: "ampCommand"
        label: "Amp CLI"
        description: "Lists threads in the launcher"
        placeholder: "amp"
        defaultValue: "amp"
    }

    StringSetting {
        settingKey: "openCommand"
        label: "Open command"
        description: "Gets the thread URL as its last argument"
        placeholder: "xdg-open"
        defaultValue: "xdg-open"
    }

    StringSetting {
        settingKey: "ampUrl"
        label: "Amp URL"
        placeholder: "https://ampcode.com"
        defaultValue: "https://ampcode.com"
    }
}
