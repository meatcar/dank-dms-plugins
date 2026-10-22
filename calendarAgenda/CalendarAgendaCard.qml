import QtQuick
import qs.Common
import qs.Modules.Plugins

DashCardComponent {
    id: root

    opensTab: false
    property string currentView: agendaEvents.setting("defaultView", "agenda")

    AgendaEvents {
        id: agendaEvents
        config: root.pluginData
    }

    AgendaPanel {
        anchors.fill: parent
        events: agendaEvents
        view: root.currentView
        onViewSelected: view => root.currentView = view
    }
}
