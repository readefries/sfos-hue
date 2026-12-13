import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.lampje 1.0
import "../components/schedules.js" as Schedules

// The schedules the automations container runs for the Zigbee2MQTT lights, kept on the broker.
Page {
    id: page

    readonly property bool ready: hue.schedules.loaded && hue.mqttState === HueClient.MqttConnected

    function formatTime(hour, minute) {
        return Format.formatDate(new Date(2000, 0, 1, hour, minute), Formatter.TimeValue)
    }

    function edit(index, entry) {
        pageStack.push(Qt.resolvedUrl("MqttScheduleDialog.qml"), { index: index, entry: entry })
    }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: hue.schedules.entries

        header: PageHeader {
            title: qsTr("Zigbee schedules")
        }

        PullDownMenu {
            MenuItem {
                text: qsTr("Add")
                enabled: page.ready
                onClicked: page.edit(-1, hue.schedules.blank("wake_up"))
            }
        }

        delegate: ListItem {
            id: item
            contentHeight: Math.max(column.height + 2 * Theme.paddingMedium, Theme.itemSizeMedium)

            onClicked: page.edit(index, modelData)

            Column {
                id: column
                anchors {
                    left: parent.left
                    leftMargin: Theme.horizontalPageMargin
                    right: toggle.left
                    verticalCenter: parent.verticalCenter
                }

                Label {
                    width: parent.width
                    text: modelData.name
                    truncationMode: TruncationMode.Fade
                    color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
                    opacity: modelData.enabled ? 1.0 : Theme.opacityHigh
                }

                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: modelData.enabled ? Theme.highlightColor : Theme.secondaryColor
                    text: Schedules.mqttWhenText(modelData, Qt.locale(), page.formatTime)
                }

                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    text: Schedules.mqttWhatText(modelData)
                }
            }

            Switch {
                id: toggle
                anchors {
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin - Theme.paddingLarge
                    verticalCenter: parent.verticalCenter
                }
                checked: modelData.enabled
                automaticCheck: false
                enabled: page.ready
                onClicked: hue.schedules.setEnabled(index, !modelData.enabled)
            }
        }

        ViewPlaceholder {
            enabled: list.count === 0
            text: hue.schedules.loaded ? qsTr("No schedules") : qsTr("Loading…")
            hintText: hue.schedules.loaded ? qsTr("Pull down to add one") : ""
        }

        VerticalScrollDecorator {}
    }
}
