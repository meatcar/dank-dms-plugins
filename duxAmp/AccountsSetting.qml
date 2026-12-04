import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

Column {
    id: root

    readonly property var palette: ["#4f8cff", "#c678dd", "#98c379", "#e5c07b", "#e06c75", "#56b6c2"]
    property var items: []
    property string pendingColor: ""
    readonly property string newColor: pendingColor || palette[items.length % palette.length]

    width: parent.width
    spacing: Theme.spacingM

    // NOTE: both the duxAmp and amp settings pages edit duxAmp's "accounts" key.
    function load() {
        items = PluginService.loadPluginData("duxAmp", "accounts", []) || [];
    }

    function save(next) {
        items = next;
        PluginService.savePluginData("duxAmp", "accounts", next);
    }

    function setColor(index, color) {
        const next = items.slice();
        next[index] = Object.assign({}, next[index], {
            "color": color
        });
        save(next);
    }

    function remove(index) {
        const next = items.slice();
        next.splice(index, 1);
        save(next);
    }

    function add() {
        const name = nameField.text.trim();
        if (!name)
            return;
        save(items.concat([
            {
                "name": name,
                "color": newColor,
                "tokenCommand": tokenField.text.trim(),
                "apiTokenCommand": apiTokenField.text.trim()
            }
        ]));
        nameField.text = "";
        tokenField.text = "";
        apiTokenField.text = "";
        pendingColor = "";
        nameField.forceActiveFocus();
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

        width: 36
        height: 36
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

    StyledText {
        text: "Amp accounts"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "Shared by the Puck and Amp plugins. Click a swatch to change its color. Type an account name or prefix (\"wrk\", \"p\") as the first word in :amp or :puck to filter or send as that account. The token command prints an Amp access token for the thread list; empty uses the CLI's active account. The Threads API command prints a personal access token so Puck can follow and answer the threads it starts"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Flow {
        width: parent.width
        spacing: Theme.spacingS

        DTextField {
            id: nameField

            width: 120
            placeholderText: "Name"
            Keys.onReturnPressed: root.add()
        }

        Swatch {
            color: root.newColor
            onClicked: root.pickColor("New account color", root.newColor, c => root.pendingColor = c)
        }

        DTextField {
            id: tokenField

            width: 240
            placeholderText: "Token command (optional)"
            Keys.onReturnPressed: root.add()
        }

        DTextField {
            id: apiTokenField

            width: 240
            placeholderText: "Threads API token command (optional)"
            Keys.onReturnPressed: root.add()
        }

        DButton {
            width: 50
            height: 36
            text: I18n.tr("Add")
            onClicked: root.add()
        }
    }

    Repeater {
        model: root.items

        StyledRect {
            required property int index
            required property var modelData

            width: root.width
            height: 44
            radius: Theme.cornerRadius
            color: Theme.chipSurface
            border.width: 0

            Row {
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingM

                Swatch {
                    width: 28
                    height: 28
                    anchors.verticalCenter: parent.verticalCenter
                    color: modelData.color || Theme.primary
                    onClicked: root.pickColor(modelData.name, color, c => root.setColor(index, c))
                }

                StyledText {
                    width: 120
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name || ""
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                    elide: Text.ElideRight
                }

                StyledText {
                    width: 180
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.tokenCommand || "CLI active account"
                    color: modelData.tokenCommand ? Theme.surfaceText : Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeMedium
                    elide: Text.ElideRight
                }

                StyledText {
                    width: 180
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.apiTokenCommand || "No thread following"
                    color: modelData.apiTokenCommand ? Theme.surfaceText : Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeMedium
                    elide: Text.ElideRight
                }
            }

            ListSettingRemoveButton {
                onClicked: root.remove(index)
            }
        }
    }

    StyledText {
        text: "No accounts: Puck and the thread list use the CLI's active account"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        visible: root.items.length === 0
    }
}
