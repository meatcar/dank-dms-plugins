import QtQuick
import qs.Services
import qs.Modules.Settings.Widgets

SettingsTextFieldRow {
    id: root

    required property string key
    property string fallback: ""

    function load() {
        value = PluginService.loadPluginData("duxAmp", key, fallback) || fallback;
    }

    Component.onCompleted: load()
    onEditingFinished: v => {
        const next = v.trim() || fallback;
        if (next !== PluginService.loadPluginData("duxAmp", key, fallback))
            PluginService.savePluginData("duxAmp", key, next);
        value = next;
    }
}
