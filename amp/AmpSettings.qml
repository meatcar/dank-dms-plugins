import QtQuick
import qs.Modules.Plugins
import "../duxAmp"

PluginSettings {
    id: root

    pluginId: "amp"

    AccountsSetting {}

    StringSetting {
        settingKey: "ampCommand"
        label: "Amp CLI"
        description: "Lists threads"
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
