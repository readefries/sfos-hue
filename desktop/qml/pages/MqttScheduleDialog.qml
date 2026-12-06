import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import harbour.lampje 1.0
import "../components"
import "../components/schedules.js" as Schedules

// Adds (index -1) or changes a schedule of the automations container.
FormPage {
    id: form

    property int index: -1
    property var entry: ({})

    property string kind: entry.kind || "wake_up"
    property var chosenDays: (entry.days || []).slice()
    property var chosenTargets: (entry.targets || []).slice()
    readonly property var parsed: Schedules.parseTime(entry.time || "07:00")
    readonly property var targets: hue.schedules.targets()
    readonly property var scenes: hue.schedules.scenes()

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
        var timeType = ["time", "sunrise", "sunset"][typeBox.currentIndex]
        var v = {
            name: nameField.text,
            kind: kind,
            enabled: entry.enabled !== false,
            time: Schedules.composeTime(timeType, hourBox.value, minuteBox.value, offsetBox.value),
            days: chosenDays,
            targets: chosenTargets
        }
        if (kind === "wake_up") {
            v.brightness = brightnessBox.value
            v.transition = transitionBox.value
            v.turn_off_after_seconds = offAfterBox.value > 0 ? offAfterBox.value : null
        } else if (kind === "scene") {
            v.scene = scenes[sceneBox.currentIndex]
        }
        return v
    }

    readonly property string problem: hue.schedules.check(index, values())

    title: index < 0 ? qsTr("New schedule") : entry.name
    canAccept: problem === "" && hue.schedules.loaded && hue.mqttState === HueClient.MqttConnected
    deleteText: index < 0 ? "" : qsTr("Delete")
    deleteQuestion: entry.name || ""

    onAccepted: hue.schedules.save(index, values())
    onDeleteConfirmed: hue.schedules.remove(index)

    Kirigami.FormLayout {
        QQC2.TextField {
            id: nameField
            Kirigami.FormData.label: qsTr("Name")
            text: form.entry.name || ""
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: qsTr("Does")
            model: Schedules.mqttKinds.map(Schedules.mqttKindName)
            currentIndex: Schedules.mqttKinds.indexOf(form.kind)
            onActivated: form.kind = Schedules.mqttKinds[currentIndex]
        }

        QQC2.ComboBox {
            id: sceneBox
            Kirigami.FormData.label: qsTr("Scene")
            visible: form.kind === "scene"
            model: form.scenes.map(Schedules.sceneName)
            currentIndex: Math.max(0, form.scenes.indexOf(form.entry.scene))
        }

        QQC2.ComboBox {
            id: typeBox
            Kirigami.FormData.label: qsTr("At")
            model: [qsTr("A time"), qsTr("Sunrise"), qsTr("Sunset")]
            currentIndex: ["time", "sunrise", "sunset"].indexOf(form.parsed.type)
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Time")
            visible: typeBox.currentIndex === 0
            QQC2.SpinBox {
                id: hourBox
                from: 0
                to: 23
                value: form.parsed.hour
                editable: true
                textFromValue: function(value) { return Schedules.pad(value) }
            }
            QQC2.Label { text: ":" }
            QQC2.SpinBox {
                id: minuteBox
                from: 0
                to: 59
                value: form.parsed.minute
                editable: true
                wrap: true
                textFromValue: function(value) { return Schedules.pad(value) }
            }
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Minutes after")
            visible: typeBox.currentIndex !== 0
            QQC2.SpinBox {
                id: offsetBox
                from: -180
                to: 180
                value: form.parsed.offset
                editable: true
            }
            QQC2.Label {
                color: Kirigami.Theme.disabledTextColor
                text: qsTr("(negative: before)")
            }
        }

        Repeater {
            model: Schedules.daysInLocaleOrder(Qt.locale())
            delegate: QQC2.CheckBox {
                Kirigami.FormData.label: index === 0 ? qsTr("Days") : ""
                text: modelData.name
                checked: form.chosenDays.indexOf(modelData.key) >= 0
                onToggled: form.chosenDays = form.toggle(form.chosenDays, modelData.key)
            }
        }

        Repeater {
            model: form.targets
            delegate: QQC2.CheckBox {
                Kirigami.FormData.label: index === 0 ? qsTr("Lights and rooms") : ""
                text: modelData
                checked: form.chosenTargets.indexOf(modelData) >= 0
                onToggled: form.chosenTargets = form.toggle(form.chosenTargets, modelData)
            }
        }

        QQC2.SpinBox {
            id: brightnessBox
            Kirigami.FormData.label: qsTr("Brightness")
            visible: form.kind === "wake_up"
            from: 0
            to: 254
            value: form.entry.brightness !== undefined ? form.entry.brightness : 254
            editable: true
        }

        QQC2.SpinBox {
            id: transitionBox
            Kirigami.FormData.label: qsTr("Fade in (seconds)")
            visible: form.kind === "wake_up"
            from: 0
            to: 7200
            stepSize: 30
            value: form.entry.transition !== undefined ? form.entry.transition : 600
            editable: true
        }

        QQC2.SpinBox {
            id: offAfterBox
            Kirigami.FormData.label: qsTr("Off after (seconds)")
            visible: form.kind === "wake_up"
            from: 0
            to: 86400
            stepSize: 60
            value: form.entry.turn_off_after_seconds || 0
            editable: true
        }

        QQC2.Label {
            visible: form.problem !== ""
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            color: Kirigami.Theme.negativeTextColor
            text: form.problem
        }
    }
}
