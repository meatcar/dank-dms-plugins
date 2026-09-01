import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Widgets

PluginSettings {
    id: root
    pluginId: "helloWorld"

    StringSetting {
        settingKey: "greeting"
        label: "Greeting"
        description: "Text shown in the bar"
        defaultValue: "Hello, world!"
    }
}
