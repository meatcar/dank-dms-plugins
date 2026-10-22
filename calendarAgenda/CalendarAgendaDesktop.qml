import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.DCommon.Widgets

DesktopPluginComponent {
    id: root

    widgetWidth: 380
    widgetHeight: 420
    minWidth: 260
    minHeight: 220
    property bool acceptsKeyboardFocus: true

    property string currentView: agendaEvents.setting("defaultView", "agenda")

    AgendaEvents {
        id: agendaEvents
        config: root.pluginData
    }

    DCard {
        anchors.fill: parent
        pad: Theme.spacingM

        AgendaPanel {
            anchors.fill: parent
            events: agendaEvents
            view: root.currentView
            onViewSelected: view => root.currentView = view
        }
    }
}
