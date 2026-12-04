import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

Column {
    id: root

    required property string ampUrl
    readonly property var palette: ["#4f8cff", "#c678dd", "#98c379", "#e5c07b", "#e06c75", "#56b6c2"]
    property var items: []
    property bool formOpen: false
    property int editing: -1
    property string formColor: ""

    width: parent?.width ?? 0

    function load() {
        items = PluginService.loadPluginData("duxAmp", "accounts", []) || [];
    }

    function save(next) {
        items = next;
        PluginService.savePluginData("duxAmp", "accounts", next);
    }

    function remove(index) {
        const next = items.slice();
        next.splice(index, 1);
        save(next);
        formOpen = false;
    }

    function openForm(index) {
        const account = items[index] ?? {};
        editing = index;
        formColor = account.color || palette[items.length % palette.length];
        nameRow.value = account.name || "";
        tokenRow.value = account.tokenCommand || "";
        apiTokenRow.value = account.apiTokenCommand || "";
        formOpen = true;
    }

    function submit() {
        const name = nameRow.value.trim();
        if (!name)
            return;
        const next = items.slice();
        next.splice(editing < 0 ? next.length : editing, editing < 0 ? 0 : 1, {
            "name": name,
            "color": formColor,
            "tokenCommand": tokenRow.value.trim(),
            "apiTokenCommand": apiTokenRow.value.trim()
        });
        save(next);
        formOpen = false;
    }

    function pickColor(title, current, done) {
        const picker = PopoutService.colorPickerModal;
        if (!picker)
            return;
        picker.selectedColor = current;
        picker.pickerTitle = title;
        picker.onColorSelectedCallback = c => done(c.toString());
        picker.show();
    }

    Component.onCompleted: load()

    Connections {
        target: PluginService

        function onPluginDataChanged(id) {
            if (id === "duxAmp")
                root.load();
        }
    }

    component Swatch: Rectangle {
        id: swatch

        signal clicked

        width: 28
        height: 28
        radius: Theme.cornerRadius
        border.color: swatchArea.containsMouse ? Theme.primary : Theme.outlineStrong
        border.width: 2

        MouseArea {
            id: swatchArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: swatch.clicked()
        }
    }

    component LinkButton: DButton {
        property string url

        iconName: "open_in_new"
        text: "Get token"
        onClicked: Qt.openUrlExternally(url)
    }

    SettingsSectionLabel {
        text: "Accounts"

        actions: DButton {
            iconName: "person_add"
            text: "Add account"
            onClicked: root.openForm(-1)
        }
    }

    SettingsGroup {
        slotColor: SettingsMetrics.controlColor

        SettingsRow {
            subtitle: root.items.length === 0 ? "Optional. Without accounts, Puck uses the browser's Amp sign-in and the thread list uses the CLI's. Add one per Amp account to give each its own sign-in and color." : "Type an account's name or prefix as the first word in :amp to use it. Click an account to edit it."
        }

        Repeater {
            model: root.items

            SettingsRow {
                required property int index
                required property var modelData

                title: modelData.name || ""
                subtitle: (modelData.tokenCommand ? "Thread list: own token" : "Thread list: CLI account") + " · " + (modelData.apiTokenCommand ? "Follows threads" : "Doesn't follow threads")
                clickable: true
                active: root.formOpen && root.editing === index
                onClicked: root.openForm(index)

                leading: Swatch {
                    anchors.verticalCenter: parent.verticalCenter
                    color: modelData.color || Theme.primary
                    onClicked: root.pickColor(modelData.name, color, c => {
                        const next = root.items.slice();
                        next[index] = Object.assign({}, modelData, {
                            "color": c
                        });
                        root.save(next);
                    })
                }

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "delete"
                    tooltipText: "Remove " + modelData.name
                    onClicked: root.remove(index)
                }
            }
        }

        TextRow {
            visible: root.items.length === 0 && !root.formOpen
            key: "apiTokenCommand"
            text: "Follow threads token command"
            description: "Prints a personal access token. Empty: Puck doesn't follow the threads it starts"
            placeholderText: "secret-tool lookup service ampcode.com kind pat"

            actions: LinkButton {
                url: root.ampUrl + "/settings/access-tokens"
            }
        }

        SettingsTextFieldRow {
            id: nameRow

            visible: root.formOpen
            text: root.editing < 0 ? "New account name" : "Name"
            description: root.editing < 0 ? "Such as work or personal" : "Renaming signs this account in to Puck again"
            onAccepted: root.submit()

            actions: Swatch {
                color: root.formColor
                onClicked: root.pickColor(nameRow.value || "New account", root.formColor, c => root.formColor = c)
            }
        }

        SettingsTextFieldRow {
            id: tokenRow

            visible: root.formOpen
            text: "Thread list token command"
            description: "Prints an Amp access token. Empty: the account amp login signed in to"
            placeholderText: "secret-tool lookup service ampcode.com kind amp-work"
            onAccepted: root.submit()

            actions: LinkButton {
                url: root.ampUrl + "/settings/security#access-token"
            }
        }

        SettingsTextFieldRow {
            id: apiTokenRow

            visible: root.formOpen
            text: "Follow threads token command"
            description: "Prints a personal access token. Empty: Puck doesn't follow the threads it starts"
            placeholderText: "secret-tool lookup service ampcode.com kind pat"
            onAccepted: root.submit()

            actions: LinkButton {
                url: root.ampUrl + "/settings/access-tokens"
            }
        }

        SettingsRow {
            visible: root.formOpen

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS

                DButton {
                    text: "Cancel"
                    backgroundColor: "transparent"
                    textColor: Theme.primary
                    onClicked: root.formOpen = false
                }

                DButton {
                    enabled: nameRow.value.trim() !== ""
                    iconName: "check"
                    text: root.editing < 0 ? "Add" : "Save"
                    onClicked: root.submit()
                }
            }
        }
    }
}
