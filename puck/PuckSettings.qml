import QtQuick
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "puck"

    AccountsSetting {}

    ToggleSetting {
        settingKey: "notify"
        label: "Notify on replies"
        description: "Send a notification when Puck answers a message from the launcher, IPC, or a closed window"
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
}
