import QtCore
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The way to the MQTT broker from elsewhere: address and client certificate.
Kirigami.ScrollablePage {
    id: page

    property string certificateFile
    property string certificateError
    property bool certificateImported

    title: qsTr("Away from home")

    function save() {
        hue.setRemoteAddress(addressField.text)
        if (hue.remoteAddress !== "")
            hue.checkRemote()
    }

    function importCertificate() {
        certificateError = hue.importCertificate(certificateFile, passwordField.text)
        certificateImported = certificateError === ""
        passwordField.text = ""
        if (certificateImported) {
            certificateFile = ""
            if (hue.remoteAddress !== "")
                hue.checkRemote()
        }
    }

    Component.onCompleted: hue.clearCheck()

    actions: [
        Kirigami.Action {
            text: qsTr("Close")
            icon.name: "dialog-close"
            shortcut: "Escape"
            onTriggered: applicationWindow().closeForm()
        }
    ]

    // Goes through the desktop's file chooser, so the app needs no access to files itself.
    FileDialog {
        id: fileDialog
        title: qsTr("Client certificate")
        currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        nameFilters: [qsTr("Certificates (*.p12 *.pfx)")]
        onAccepted: {
            page.certificateFile = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""))
            page.certificateError = ""
            page.certificateImported = false
            passwordField.forceActiveFocus()
        }
    }

    Kirigami.PromptDialog {
        id: confirmRemove
        title: qsTr("Remove certificate")
        subtitle: hue.certificateName
        standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel
        onAccepted: {
            page.certificateImported = false
            hue.removeCertificate()
        }
    }

    Kirigami.FormLayout {
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
            text: qsTr("When the broker isn't reachable at home, Zigbee lights go through this address (MQTT over WebSocket). Lights on a Hue bridge only work at home.")
        }
        QQC2.TextField {
            id: addressField
            Kirigami.FormData.label: qsTr("Address")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            placeholderText: "lights.example.com"
            text: hue.remoteAddress.replace("wss://", "")
            focus: true
            onAccepted: page.save()
        }
        QQC2.Button {
            text: qsTr("Save and test")
            icon.name: "network-connect"
            enabled: !hue.checking
            onClicked: page.save()
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            visible: text !== ""
            wrapMode: Text.Wrap
            color: hue.checking ? Kirigami.Theme.disabledTextColor
                 : hue.checkOk ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor
            text: hue.checking ? qsTr("Testing the connection…")
                : hue.checkOk ? "✓ " + hue.checkMessage : hue.checkMessage
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: qsTr("Client certificate")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
            text: qsTr("If your server wants one. The .p12 file can be deleted after importing.")
        }
        QQC2.Label {
            Kirigami.FormData.label: qsTr("Certificate")
            visible: hue.certificateName !== ""
            text: hue.certificateName
        }
        QQC2.Label {
            Kirigami.FormData.label: qsTr("Valid until")
            visible: hue.certificateName !== ""
            text: hue.certificateExpiry.toLocaleDateString(Qt.locale(), Locale.LongFormat)
        }
        QQC2.Label {
            visible: page.certificateImported
            color: Kirigami.Theme.positiveTextColor
            text: "✓ " + qsTr("Password correct, certificate imported")
        }
        QQC2.Label {
            Kirigami.FormData.label: qsTr("File")
            visible: page.certificateFile !== ""
            text: page.certificateFile.split("/").pop()
        }
        Kirigami.PasswordField {
            id: passwordField
            Kirigami.FormData.label: qsTr("Password of the file")
            visible: page.certificateFile !== ""
            onAccepted: page.importCertificate()
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            visible: page.certificateError !== ""
            wrapMode: Text.Wrap
            color: Kirigami.Theme.negativeTextColor
            text: page.certificateError
        }
        RowLayout {
            QQC2.Button {
                visible: page.certificateFile !== ""
                text: qsTr("Import")
                icon.name: "document-import"
                onClicked: page.importCertificate()
            }
            QQC2.Button {
                text: qsTr("Choose a file…")
                icon.name: "document-open"
                onClicked: fileDialog.open()
            }
            QQC2.Button {
                visible: hue.certificateName !== ""
                text: qsTr("Remove")
                icon.name: "edit-delete"
                onClicked: confirmRemove.open()
            }
        }
    }
}
