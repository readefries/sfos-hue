import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.lampje 1.0
import "../components/coveractions.js" as CoverActions

Page {
    id: page

    RemorsePopup {
        id: remorse
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height

        Column {
            id: column
            width: parent.width

            PageHeader {
                title: qsTr("Settings")
            }

            SectionHeader {
                text: qsTr("Cover")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("The buttons on the app's cover, while it runs in the background")
            }
            ValueButton {
                label: qsTr("Left button")
                value: CoverActions.describe(hue.coverActions[0])
                onClicked: pageStack.push(Qt.resolvedUrl("CoverActionPage.qml"), { slot: 0 })
            }
            ValueButton {
                label: qsTr("Right button")
                value: CoverActions.describe(hue.coverActions[1])
                onClicked: pageStack.push(Qt.resolvedUrl("CoverActionPage.qml"), { slot: 1 })
            }

            SectionHeader {
                text: qsTr("Zigbee (MQTT)")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !hue.mqttConfigured
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("Lights and sensors from zigbee2mqtt, through an MQTT broker")
            }
            DetailItem {
                label: qsTr("Broker")
                visible: hue.mqttConfigured
                value: hue.mqttHost + ":" + hue.mqttPort
            }
            DetailItem {
                label: qsTr("Status")
                visible: hue.mqttConfigured
                value: {
                    switch (hue.mqttState) {
                    case HueClient.MqttConnected: return hue.mqttAway ? qsTr("Connected, away from home") : qsTr("Connected")
                    case HueClient.MqttConnecting: return qsTr("Connecting")
                    case HueClient.MqttReconnecting: return qsTr("Waiting to reconnect")
                    case HueClient.MqttRefused: return qsTr("Refused")
                    default: return ""
                    }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: hue.mqttError !== "" && hue.mqttState !== HueClient.MqttConnected
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.errorColor
                text: hue.mqttError
            }
            Item {
                width: 1
                height: Theme.paddingLarge
            }
            ButtonLayout {
                width: parent.width
                Button {
                    text: hue.mqttConfigured ? qsTr("Change") : qsTr("Set up")
                    onClicked: pageStack.push(Qt.resolvedUrl("MqttDialog.qml"))
                }
                Button {
                    visible: hue.mqttConfigured
                    text: qsTr("Remove")
                    onClicked: remorse.execute(qsTr("Removing broker"), function() { hue.forgetMqtt() })
                }
            }
            ValueButton {
                visible: hue.mqttConfigured
                label: qsTr("Away from home")
                value: hue.remoteAddress.replace("wss://", "") || qsTr("Off")
                onClicked: pageStack.push(Qt.resolvedUrl("AwayPage.qml"))
            }
            Item {
                width: 1
                height: Theme.paddingLarge
            }

            SectionHeader {
                text: qsTr("Bridge")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !hue.configured
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("No Hue bridge. It's optional: Zigbee lights work through MQTT alone.")
            }
            DetailItem {
                visible: hue.configured
                label: qsTr("Name")
                value: hue.bridgeName
            }
            DetailItem {
                visible: hue.configured
                label: qsTr("Address")
                value: hue.bridgeHost
            }
            DetailItem {
                visible: hue.configured
                label: qsTr("Status")
                value: {
                    switch (hue.state) {
                    case HueClient.Connected: return qsTr("Connected")
                    case HueClient.Connecting: return qsTr("Connecting")
                    case HueClient.Reconnecting: return qsTr("Waiting to reconnect")
                    case HueClient.Unauthorized: return qsTr("Not paired")
                    case HueClient.Untrusted: return qsTr("Certificate changed")
                    default: return ""
                    }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: hue.configured && hue.lastError !== "" && hue.state !== HueClient.Connected
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.errorColor
                text: hue.lastError
            }

            Item {
                width: 1
                height: Theme.paddingLarge
            }

            ButtonLayout {
                width: parent.width
                Button {
                    visible: !hue.configured
                    text: qsTr("Connect a bridge")
                    onClicked: pageStack.push(Qt.resolvedUrl("SetupPage.qml"))
                }
                Button {
                    visible: hue.configured
                    text: qsTr("Reconnect")
                    onClicked: hue.reconnect()
                }
                Button {
                    visible: hue.configured
                    text: qsTr("Forget bridge")
                    onClicked: remorse.execute(qsTr("Forgetting bridge"), function() { hue.forget() })
                }
            }

            Item {
                width: 1
                height: Theme.paddingLarge
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: hue.configured
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("Forgetting only removes the bridge from this phone. To revoke the app's access, remove \"lampje#sailfishos\" in the Hue app.")
            }

            SectionHeader {
                text: qsTr("About")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: "Lampje " + Qt.application.version + "\n"
                      + qsTr("Free software under the GNU Affero General Public License, version 3 or later.")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.WrapAnywhere
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: sourceButton.url
            }
            Item {
                width: 1
                height: Theme.paddingLarge
            }
            Button {
                id: sourceButton
                readonly property string url: "https://github.com/readefries/sfos-hue"
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Source code")
                onClicked: Qt.openUrlExternally(url)
            }
            Item {
                width: 1
                height: Theme.paddingLarge
            }
        }

        VerticalScrollDecorator {}
    }
}
