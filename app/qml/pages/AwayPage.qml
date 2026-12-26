import QtQuick 2.0
import Sailfish.Silica 1.0

// The way to the MQTT broker from elsewhere: address and client certificate.
Page {
    id: page

    property string certificateFile: hue.findCertificateFile()
    property string certificateError
    property bool certificateImported

    function save() {
        hue.setRemoteAddress(addressField.text)
        if (hue.remoteAddress !== "")
            hue.checkRemote()
    }

    Component.onCompleted: hue.clearCheck()

    RemorsePopup {
        id: remorse
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: qsTr("Away from home")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("When the broker isn't reachable at home, Zigbee lights go through this address (MQTT over WebSocket). Lights on a Hue bridge only work at home.")
            }
            TextField {
                id: addressField
                width: parent.width
                label: qsTr("Address")
                placeholderText: qsTr("Address, e.g. lights.example.com")
                text: hue.remoteAddress.replace("wss://", "")
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText | Qt.ImhUrlCharactersOnly
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: {
                    focus = false
                    page.save()
                }
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Save and test")
                enabled: !hue.checking
                onClicked: page.save()
            }
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                size: BusyIndicatorSize.Small
                visible: running
                running: hue.checking
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text !== ""
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeSmall
                color: hue.checkOk ? Theme.highlightColor : Theme.errorColor
                text: hue.checkOk ? "✓ " + hue.checkMessage : hue.checkMessage
            }

            SectionHeader {
                text: qsTr("Client certificate")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("If your server wants one. Put the .p12 file in Downloads; it can be deleted after importing.")
            }
            DetailItem {
                visible: hue.certificateName !== ""
                label: qsTr("Certificate")
                value: hue.certificateName
            }
            DetailItem {
                visible: hue.certificateName !== ""
                label: qsTr("Valid until")
                value: Qt.formatDate(hue.certificateExpiry, Qt.DefaultLocaleLongDate)
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: page.certificateImported
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.highlightColor
                text: "✓ " + qsTr("Password correct, certificate imported")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: page.certificateImported && text !== ""
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeSmall
                color: hue.checking || hue.checkOk ? Theme.highlightColor : Theme.errorColor
                text: hue.checking ? qsTr("Testing the connection…")
                    : hue.checkOk ? "✓ " + hue.checkMessage : hue.checkMessage
            }
            DetailItem {
                visible: passwordField.visible
                label: qsTr("Found")
                value: page.certificateFile.split("/").pop()
            }
            PasswordField {
                id: passwordField
                visible: page.certificateFile !== "" && !page.certificateImported
                width: parent.width
                label: page.certificateError !== "" ? page.certificateError : qsTr("Password of the file")
                placeholderText: label
                errorHighlight: page.certificateError !== ""
                onTextChanged: if (text !== "") page.certificateError = ""
                EnterKey.enabled: text !== ""
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: importButton.importFile()
            }
            ButtonLayout {
                Button {
                    id: importButton

                    function importFile() {
                        var error = hue.importCertificate(page.certificateFile, passwordField.text)
                        passwordField.text = ""
                        passwordField.focus = false
                        page.certificateError = error
                        page.certificateImported = error === ""
                        if (error === "" && hue.remoteAddress !== "")
                            hue.checkRemote()
                    }

                    visible: passwordField.visible
                    enabled: passwordField.text !== ""
                    text: qsTr("Import")
                    onClicked: importFile()
                }
                Button {
                    visible: hue.certificateName !== ""
                    text: qsTr("Remove")
                    onClicked: remorse.execute(qsTr("Removing certificate"), function() {
                        page.certificateImported = false
                        hue.removeCertificate()
                    })
                }
                Button {
                    visible: page.certificateFile === ""
                    text: qsTr("Look for a file")
                    onClicked: page.certificateFile = hue.findCertificateFile()
                }
            }
        }

        VerticalScrollDecorator {}
    }
}
