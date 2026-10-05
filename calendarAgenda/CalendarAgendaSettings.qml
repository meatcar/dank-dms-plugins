import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import "agenda.js" as Agenda

PluginSettings {
    id: root

    pluginId: "calendarAgenda"

    property string editingVariantId: ""

    function loadVariantForEditing(v) {
        editingVariantId = v.id || "";
        nameField.text = v.name || "";
        lookaheadSlider.value = v.lookaheadHours || 12;
        clusterSlider.value = v.clusterMinutes || 15;
        sectionSlider.value = v.maxTitlePx || 180;
        countdownOnlyToggle.checked = v.countdownOnly === true;
        showAgoToggle.checked = v.showAgo !== false;
        hideIdleToggle.checked = v.hideWhenIdle ?? loadValue("hideWhenIdle", false);
    }

    function clearForm() {
        editingVariantId = "";
        nameField.text = "";
        lookaheadSlider.value = 12;
        clusterSlider.value = 15;
        sectionSlider.value = 180;
        countdownOnlyToggle.checked = false;
        showAgoToggle.checked = true;
        hideIdleToggle.checked = loadValue("hideWhenIdle", false);
    }

    StyledText {
        width: parent.width
        text: "Defaults"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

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
        label: "Max bar section length"
        description: "Event titles share this space. Applies to height on vertical bars. Horizontal docks use a wider, two-line layout."
        defaultValue: 180
        minimum: 60
        maximum: 400
        unit: "px"
    }

    ToggleSetting {
        settingKey: "countdownOnly"
        label: "Countdown only"
        description: "Hide event titles; show just the countdown"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "showAgo"
        label: "Show \"ago\""
        description: "Mark events that already started with \"ago\""
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "hideWhenIdle"
        label: "Hide when idle"
        description: "Hide the entire bar or dock widget when there are no ongoing or upcoming timed events within Lookahead. Agenda stays available in other contexts."
        defaultValue: false
    }

    SelectionSetting {
        settingKey: "defaultView"
        label: "Default panel view"
        description: "Choose the initial view for panels and cards. Right-click always opens Agenda."
        defaultValue: "agenda"
        options: [
            {
                label: "Agenda",
                value: "agenda"
            },
            {
                label: "Upcoming",
                value: "upcoming"
            }
        ]
    }

    StringSetting {
        settingKey: "hiddenDuplicateTitles"
        label: "Hidden duplicate titles"
        description: "Comma-separated exact titles; hide matching upcoming events when another event has the same start and end. Agenda remains unfiltered."
        defaultValue: ""
        placeholder: "Busy"
    }

    StringSetting {
        settingKey: "hiddenDuplicateUrlKeywords"
        label: "Hidden duplicate URL keywords"
        description: "Comma-separated URL fragments; hide matching upcoming events when another event has the same start and end. Agenda remains unfiltered."
        defaultValue: ""
        placeholder: "notion.so"
    }

    StringSetting {
        settingKey: "meetingKeywords"
        label: "Meeting link keywords"
        description: "Comma-separated; built-in providers require join paths, custom fragments are case-sensitive. Google and Outlook wrappers are unwrapped. Clear to disable call detection, not link opening."
        defaultValue: Agenda.DEFAULT_KEYWORDS
        placeholder: Agenda.DEFAULT_KEYWORDS
    }

    StringSetting {
        settingKey: "browserCommand"
        label: "Open links with"
        description: "Command that receives the meeting URL; use a browser-specific flag such as --new-window when needed"
        defaultValue: "xdg-open"
        placeholder: "xdg-open"
    }

    StyledText {
        width: parent.width
        text: "Bar and dock variants"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "Variants override the defaults. Add \"Calendar Agenda - <name>\" through the bar or dock widget picker for independently configured instances."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledRect {
        width: parent.width
        height: formColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: formColumn

            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            Row {
                width: parent.width
                spacing: Theme.spacingM

                StyledText {
                    text: root.editingVariantId ? "Edit Variant" : "Create New Variant"
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                }

                DButton {
                    text: "Cancel"
                    iconName: "close"
                    visible: root.editingVariantId !== ""
                    onClicked: root.clearForm()
                }
            }

            Column {
                width: parent.width
                spacing: Theme.spacingXS

                StyledText {
                    text: "Variant Name *"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                DTextField {
                    id: nameField

                    width: parent.width
                    placeholderText: "e.g., Laptop"
                    onFocusStateChanged: function (hasFocus) {
                        if (hasFocus)
                            root.ensureItemVisible(nameField);
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Theme.spacingXS

                StyledText {
                    text: "Lookahead (hours)"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                DSlider {
                    id: lookaheadSlider

                    width: parent.width
                    value: 12
                    minimum: 1
                    maximum: 24
                    unit: "h"
                    onSliderValueChanged: newValue => value = newValue
                }
            }

            Column {
                width: parent.width
                spacing: Theme.spacingXS

                StyledText {
                    text: "Group window (minutes)"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                DSlider {
                    id: clusterSlider

                    width: parent.width
                    value: 15
                    minimum: 5
                    maximum: 60
                    unit: "m"
                    onSliderValueChanged: newValue => value = newValue
                }
            }

            Column {
                width: parent.width
                spacing: Theme.spacingXS

                StyledText {
                    text: "Max section length (px)"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                DSlider {
                    id: sectionSlider

                    width: parent.width
                    value: 180
                    minimum: 60
                    maximum: 400
                    unit: "px"
                    onSliderValueChanged: newValue => value = newValue
                }
            }

            Row {
                width: parent.width
                spacing: Theme.spacingL

                Column {
                    spacing: Theme.spacingXS

                    StyledText {
                        text: "Countdown only"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    DToggle {
                        id: countdownOnlyToggle

                        checked: false
                        onToggled: function (isChecked) {
                            checked = isChecked;
                        }
                    }
                }

                Column {
                    spacing: Theme.spacingXS

                    StyledText {
                        text: "Show \"ago\""
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    DToggle {
                        id: showAgoToggle

                        checked: true
                        onToggled: function (isChecked) {
                            checked = isChecked;
                        }
                    }
                }

                Column {
                    spacing: Theme.spacingXS

                    StyledText {
                        text: "Hide when idle"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    DToggle {
                        id: hideIdleToggle
                        checked: root.loadValue("hideWhenIdle", false)
                        onToggled: isChecked => checked = isChecked
                    }
                }
            }

            DButton {
                text: root.editingVariantId ? "Update Variant" : "Create Variant"
                iconName: root.editingVariantId ? "check" : "add"
                onClicked: {
                    if (!nameField.text) {
                        ToastService.showError("Please enter a variant name");
                        return;
                    }
                    const cfg = {
                        lookaheadHours: lookaheadSlider.value,
                        clusterMinutes: clusterSlider.value,
                        maxTitlePx: sectionSlider.value,
                        countdownOnly: countdownOnlyToggle.checked,
                        showAgo: showAgoToggle.checked,
                        hideWhenIdle: hideIdleToggle.checked
                    };
                    if (root.editingVariantId) {
                        cfg.name = nameField.text;
                        updateVariant(root.editingVariantId, cfg);
                    } else {
                        createVariant(nameField.text, cfg);
                    }
                    root.clearForm();
                }
            }
        }
    }

    StyledRect {
        width: parent.width
        height: listColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: listColumn

            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Existing Variants"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            StyledText {
                visible: root.variantsModel.count === 0
                text: "No variants created yet"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            Repeater {
                model: root.variantsModel

                StyledRect {
                    id: variantRow

                    required property var model

                    width: parent.width
                    height: variantInfo.height + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainer

                    Row {
                        width: parent.width - Theme.spacingM * 2
                        anchors.centerIn: parent
                        spacing: Theme.spacingM

                        Column {
                            id: variantInfo

                            width: parent.width - editButton.width - deleteButton.width - Theme.spacingXS - Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            StyledText {
                                text: variantRow.model.name || "Unnamed"
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                                width: parent.width
                                elide: Text.ElideRight
                            }

                            StyledText {
                                text: {
                                    const parts = [(variantRow.model.lookaheadHours || 12) + "h", (variantRow.model.clusterMinutes || 15) + "m", (variantRow.model.maxTitlePx || 180) + "px"];
                                    if (variantRow.model.countdownOnly === true)
                                        parts.push("countdown only");
                                    if (variantRow.model.showAgo === false)
                                        parts.push("no ago");
                                    if (variantRow.model.hideWhenIdle === true)
                                        parts.push("hide idle");
                                    return parts.join(" · ");
                                }
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                width: parent.width
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            id: editButton

                            width: 32
                            height: 32
                            radius: 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: editArea.containsMouse ? Theme.primary : "transparent"

                            DIcon {
                                anchors.centerIn: parent
                                name: "edit"
                                size: 16
                                color: editArea.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
                            }

                            MouseArea {
                                id: editArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.loadVariantForEditing(variantRow.model)
                            }
                        }

                        Rectangle {
                            id: deleteButton

                            width: 32
                            height: 32
                            radius: 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: deleteArea.containsMouse ? Theme.error : "transparent"

                            DIcon {
                                anchors.centerIn: parent
                                name: "delete"
                                size: 16
                                color: deleteArea.containsMouse ? Theme.onError : Theme.surfaceVariantText
                            }

                            MouseArea {
                                id: deleteArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: removeVariant(variantRow.model.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
