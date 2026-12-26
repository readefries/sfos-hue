import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.lampje 1.0
import "../components"

Page {
    id: page

    RoomModel {
        id: rooms
        store: hue.store
    }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: rooms

        PullDownMenu {
            MenuItem {
                text: qsTr("Settings")
                onClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
            }
            MenuItem {
                text: qsTr("Sensors and switches")
                onClicked: pageStack.push(Qt.resolvedUrl("SensorsPage.qml"))
            }
            MenuItem {
                text: qsTr("Schedules")
                visible: hue.configured
                onClicked: pageStack.push(Qt.resolvedUrl("SchedulesPage.qml"))
            }
            MenuItem {
                text: qsTr("Zigbee schedules")
                visible: hue.mqttConfigured
                onClicked: pageStack.push(Qt.resolvedUrl("MqttSchedulesPage.qml"))
            }
            MenuItem {
                text: qsTr("New room")
                onClicked: {
                    var dialog = pageStack.push(Qt.resolvedUrl("EditDialog.qml"), {
                                                    title: qsTr("New room"),
                                                    archetype: "other",
                                                    withKind: true
                                                })
                    dialog.accepted.connect(function() {
                        hue.createRoom(dialog.newName, dialog.newArchetype)
                    })
                }
            }
            MenuItem {
                text: qsTr("New zone")
                enabled: hue.online
                onClicked: pageStack.push(Qt.resolvedUrl("ZoneDialog.qml"))
            }
            MenuItem {
                text: qsTr("All lights off")
                enabled: hue.online
                onClicked: hue.allOff()
            }
        }

        header: PageHeader {
            title: hue.bridgeName || "Lampje"
            description: {
                // Away from home there's no bridge, which is fine as long as the broker is there.
                switch (hue.state) {
                case HueClient.Connecting: return hue.online ? "" : qsTr("Connecting…")
                case HueClient.Reconnecting: return hue.online ? "" : hue.lastError || qsTr("Reconnecting…")
                case HueClient.Unauthorized:
                case HueClient.Untrusted: return hue.lastError
                default: return ""
                }
            }
        }

        section {
            property: "kind"
            delegate: SectionHeader {
                text: section === "zone" ? qsTr("Zones") : qsTr("Rooms")
            }
        }

        delegate: GroupDelegate {}

        // Zigbee lights nobody put in a room yet; their page has a room picker.
        footer: Column {
            width: list.width

            SectionHeader {
                visible: unplaced.count > 0
                text: qsTr("Not in a room")
            }
            Repeater {
                model: LightModel {
                    id: unplaced
                    store: hue.store
                    withoutRoom: true
                }
                delegate: LightDelegate {
                    width: list.width
                }
            }
        }

        ViewPlaceholder {
            enabled: rooms.count === 0 && hue.online
            text: qsTr("No rooms yet")
            hintText: hue.configured ? qsTr("Rooms and zones are set up in the Hue app")
                                     : qsTr("Rooms and zones come from zigbee2mqtt's groups")
        }

        ViewPlaceholder {
            enabled: hue.state === HueClient.Unauthorized || hue.state === HueClient.Untrusted
            text: hue.lastError
            hintText: qsTr("Pull down for settings")
        }

        VerticalScrollDecorator {}
    }

    PageBusyIndicator {
        running: rooms.count === 0 && !hue.online
                 && (hue.state === HueClient.Connecting || hue.state === HueClient.Reconnecting)
    }
}
