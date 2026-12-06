import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import harbour.lampje 1.0
import "../components/schedules.js" as Schedules

// The schedules the automations container runs for the Zigbee2MQTT lights, kept on the broker.
Kirigami.ScrollablePage {
    id: page

    readonly property bool ready: hue.schedules.loaded && hue.mqttState === HueClient.MqttConnected

    title: qsTr("Zigbee schedules")

    function formatTime(hour, minute) {
        var time = new Date(2000, 0, 1, hour, minute)
        if (desktop.clockFormat === "24h")
            return time.toLocaleTimeString(Qt.locale(), "HH:mm")
        if (desktop.clockFormat === "12h")
            return time.toLocaleTimeString(Qt.locale(), "h:mm AP")
        return time.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
    }

    function edit(index, entry) {
        applicationWindow().openForm(Qt.resolvedUrl("MqttScheduleDialog.qml"), { index: index, entry: entry })
    }

    actions: [
        Kirigami.Action {
            text: qsTr("Add")
            icon.name: "list-add"
            enabled: page.ready
            onTriggered: page.edit(-1, hue.schedules.blank("wake_up"))
        }
    ]

    ListView {
        id: list
        model: hue.schedules.entries

        delegate: QQC2.ItemDelegate {
            width: list.width
            onClicked: page.edit(index, modelData)

            contentItem: RowLayout {
                spacing: Kirigami.Units.largeSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    QQC2.Label {
                        Layout.fillWidth: true
                        text: modelData.name
                        elide: Text.ElideRight
                        opacity: modelData.enabled ? 1.0 : 0.6
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: modelData.enabled ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                        text: Schedules.mqttWhenText(modelData, Qt.locale(), page.formatTime)
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        text: Schedules.mqttWhatText(modelData)
                    }
                }

                QQC2.Switch {
                    checked: modelData.enabled
                    enabled: page.ready
                    onToggled: {
                        checked = Qt.binding(function() { return modelData.enabled })
                        hue.schedules.setEnabled(index, !modelData.enabled)
                    }
                }
            }
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: list.count === 0
            text: hue.schedules.loaded ? qsTr("No schedules") : qsTr("Loading…")
            explanation: hue.schedules.loaded ? qsTr("Use Add to make one") : ""
        }
    }
}
