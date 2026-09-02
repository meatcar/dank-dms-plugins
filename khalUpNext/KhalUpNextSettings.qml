import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Widgets

PluginSettings {
    id: root

    pluginId: "khalUpNext"

    SliderSetting {
        settingKey: "lookaheadHours"
        label: "Lookahead"
        description: "How far ahead to look for the next event"
        defaultValue: 12
        minimum: 1
        maximum: 24
        unit: "h"
    }

    SliderSetting {
        settingKey: "clusterMinutes"
        label: "Group window"
        description: "Also show events starting within this many minutes of the next one"
        defaultValue: 15
        minimum: 5
        maximum: 60
        unit: "m"
    }

    SliderSetting {
        settingKey: "maxTitlePx"
        label: "Max label length"
        description: "Ellipsize event titles longer than this"
        defaultValue: 180
        minimum: 60
        maximum: 400
        unit: "px"
    }
}
