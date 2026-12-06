import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.lampje 1.0
import "../components/schedules.js" as Schedules

// Adds (index -1) or changes a schedule of the automations container. Pull down to delete.
Dialog {
    id: dialog

    property int index: -1
    property var entry: ({})

    property string kind: entry.kind || "wake_up"
    property string timeType: Schedules.parseTime(entry.time || "07:00").type
    property int hour: Schedules.parseTime(entry.time || "07:00").hour
    property int minute: Schedules.parseTime(entry.time || "07:00").minute
    property int offset: Schedules.parseTime(entry.time || "07:00").offset
    property string scene: entry.scene || "energise"
    property var chosenDays: (entry.days || []).slice()
    property var chosenTargets: (entry.targets || []).slice()
    property int brightness: entry.brightness !== undefined ? entry.brightness : 254
    property int transition: entry.transition !== undefined ? entry.transition : 600
    property int offAfter: entry.turn_off_after_seconds || 0

    function toggle(list, key) {
        var copy = list.slice()
        var i = copy.indexOf(key)
        if (i >= 0)
            copy.splice(i, 1)
        else
            copy.push(key)
        return copy
    }

    function values() {
        var v = {
            name: nameField.text,
            kind: kind,
            enabled: entry.enabled !== false,
            time: Schedules.composeTime(timeType, hour, minute, offset),
            days: chosenDays,
            targets: chosenTargets
        }
        if (kind === "wake_up") {
            v.brightness = brightness
            v.transition = transition
            v.turn_off_after_seconds = offAfter > 0 ? offAfter : null
        } else if (kind === "scene") {
            v.scene = scene
        }
        return v
    }

    readonly property string problem: hue.schedules.check(index, values())

    canAccept: problem === "" && hue.schedules.loaded && hue.mqttState === HueClient.MqttConnected

    onAccepted: hue.schedules.save(index, values())

    RemorsePopup {
        id: remorse
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height

        PullDownMenu {
            visible: dialog.index >= 0
            MenuItem {
                text: qsTr("Delete")
                onClicked: remorse.execute(qsTr("Deleting schedule"), function() {
                    hue.schedules.remove(dialog.index)
                    pageStack.pop()
                })
            }
        }

        Column {
            id: column
            width: parent.width

            DialogHeader {
                acceptText: qsTr("Save")
            }

            TextField {
                id: nameField
                width: parent.width
                label: qsTr("Name")
                placeholderText: label
                text: dialog.entry.name || ""
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: focus = false
            }

            ComboBox {
                label: qsTr("Does")
                currentIndex: Schedules.mqttKinds.indexOf(dialog.kind)
                menu: ContextMenu {
                    Repeater {
                        model: Schedules.mqttKinds
                        MenuItem {
                            text: Schedules.mqttKindName(modelData)
                            onClicked: dialog.kind = modelData
                        }
                    }
                }
            }

            ComboBox {
                visible: dialog.kind === "scene"
                label: qsTr("Scene")
                currentIndex: Math.max(0, hue.schedules.scenes().indexOf(dialog.scene))
                menu: ContextMenu {
                    Repeater {
                        model: hue.schedules.scenes()
                        MenuItem {
                            text: Schedules.sceneName(modelData)
                            onClicked: dialog.scene = modelData
                        }
                    }
                }
            }

            ComboBox {
                label: qsTr("At")
                currentIndex: ["time", "sunrise", "sunset"].indexOf(dialog.timeType)
                menu: ContextMenu {
                    MenuItem { text: qsTr("A time"); onClicked: dialog.timeType = "time" }
                    MenuItem { text: qsTr("Sunrise"); onClicked: dialog.timeType = "sunrise" }
                    MenuItem { text: qsTr("Sunset"); onClicked: dialog.timeType = "sunset" }
                }
            }

            ValueButton {
                visible: dialog.timeType === "time"
                label: qsTr("Time")
                value: Format.formatDate(new Date(2000, 0, 1, dialog.hour, dialog.minute), Formatter.TimeValue)
                onClicked: {
                    var picker = pageStack.push("Sailfish.Silica.TimePickerDialog", {
                                                    hour: dialog.hour,
                                                    minute: dialog.minute
                                                })
                    picker.accepted.connect(function() {
                        dialog.hour = picker.hour
                        dialog.minute = picker.minute
                    })
                }
            }

            Slider {
                visible: dialog.timeType !== "time"
                width: parent.width
                label: qsTr("Minutes after (negative: before)")
                minimumValue: -180
                maximumValue: 180
                stepSize: 5
                value: dialog.offset
                valueText: value
                onReleased: dialog.offset = value
            }

            SectionHeader {
                text: qsTr("Days")
            }

            Repeater {
                model: Schedules.daysInLocaleOrder(Qt.locale())
                delegate: TextSwitch {
                    text: modelData.name
                    checked: dialog.chosenDays.indexOf(modelData.key) >= 0
                    automaticCheck: false
                    onClicked: dialog.chosenDays = dialog.toggle(dialog.chosenDays, modelData.key)
                }
            }

            SectionHeader {
                text: qsTr("Lights and rooms")
            }

            Repeater {
                model: hue.schedules.targets()
                delegate: TextSwitch {
                    text: modelData
                    checked: dialog.chosenTargets.indexOf(modelData) >= 0
                    automaticCheck: false
                    onClicked: dialog.chosenTargets = dialog.toggle(dialog.chosenTargets, modelData)
                }
            }

            Slider {
                visible: dialog.kind === "wake_up"
                width: parent.width
                label: qsTr("Brightness")
                minimumValue: 0
                maximumValue: 254
                stepSize: 1
                value: dialog.brightness
                valueText: value
                onReleased: dialog.brightness = value
            }

            Slider {
                visible: dialog.kind === "wake_up"
                width: parent.width
                label: qsTr("Fade in (seconds)")
                minimumValue: 0
                maximumValue: 3600
                stepSize: 30
                value: dialog.transition
                valueText: value
                onReleased: dialog.transition = value
            }

            Slider {
                visible: dialog.kind === "wake_up"
                width: parent.width
                label: qsTr("Off after (seconds, 0: stays on)")
                minimumValue: 0
                maximumValue: 7200
                stepSize: 60
                value: dialog.offAfter
                valueText: value
                onReleased: dialog.offAfter = value
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: dialog.problem !== ""
                wrapMode: Text.Wrap
                color: Theme.errorColor
                text: dialog.problem
            }
        }
    }
}
