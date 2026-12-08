// The settings page: System Settings > Screen Locking > Appearance, or the desktop's
// wallpaper settings. First the screen saver's own settings, the same as the asciiss program
// reads, which are saved at once, as in the options on the Mac; then what Plasma keeps for
// this wallpaper (cfg_), which is saved with Apply.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../lib" as AsciiSS

ColumnLayout {
    id: page

    property string cfg_Image
    property string cfg_ImageDefault
    property bool cfg_AnimateOnBattery
    property bool cfg_AnimateOnBatteryDefault

    readonly property int wide: Kirigami.Units.gridUnit * 22

    spacing: Kirigami.Units.largeSpacing

    AsciiSS.SaverSettings {
        id: settings
        onChanged: preview.reload()
    }

    Kirigami.FormLayout {
        Layout.fillWidth: true

        Saver {
            id: preview
            Kirigami.FormData.label: "Preview:"
            // FormLayout sizes its rows by the implicit size, not Layout.preferredHeight
            implicitWidth: page.wide
            implicitHeight: Math.round(page.wide * (Screen.width > 0 ? Screen.height / Screen.width : 10 / 16))
            thumbnail: true
            animateOnBattery: true
            image: page.cfg_Image
        }

        QQC2.Label {
            Layout.maximumWidth: page.wide
            text: settings.ready ? preview.status : "The engine did not load: " + settings.error
            color: settings.ready ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.negativeTextColor
            wrapMode: Text.Wrap
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "The screen saver"
        }

        QQC2.ComboBox {
            id: animation
            Kirigami.FormData.label: "Animation:"
            enabled: settings.ready
            textRole: "text"
            valueRole: "value"
            model: settings.list("choices:general.animation")
            Component.onCompleted: currentIndex = indexOfValue(settings.get("general.animation"))
            onActivated: settings.set("general.animation", currentValue)
        }

        QQC2.SpinBox {
            Kirigami.FormData.label: "Switch after:"
            visible: animation.currentValue === "cycle"
            from: 1
            to: 30
            value: parseInt(settings.get("general.minutes")) || 5
            textFromValue: (value) => value + " min"
            valueFromText: (text) => parseInt(text)
            onValueModified: settings.set("general.minutes", String(value))
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: "Picture tube:"
            enabled: settings.ready
            textRole: "text"
            valueRole: "value"
            model: [{ value: "", text: "As it is" }].concat(settings.list("profiles"))
            onActivated: {
                if (currentValue !== "") {
                    settings.set("profile", currentValue);
                }
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: "Shader:"
            enabled: settings.ready
            textRole: "text"
            valueRole: "value"
            model: settings.list("shaders")
            Component.onCompleted: currentIndex = indexOfValue(settings.get("shadertoy.shader"))
            onActivated: settings.set("shadertoy.shader", currentValue)
        }

        QQC2.CheckBox {
            text: "Show all shaders in turn"
            enabled: settings.ready
            checked: settings.get("shadertoy.rotate") === "1"
            onToggled: settings.set("shadertoy.rotate", checked ? "1" : "0")
        }

        QQC2.CheckBox {
            text: "Status line on the reef"
            enabled: settings.ready
            checked: settings.get("reef.hud") === "1"
            onToggled: settings.set("reef.hud", checked ? "1" : "0")
        }

        QQC2.Label {
            Layout.maximumWidth: page.wide
            text: "These are saved at once. The picture tube's effects, the font and everything else are in the "
                + "settings file, which the asciiss program reads too; there you can also save profiles of "
                + "your own, as [profiles/Name]."
            wrapMode: Text.Wrap
        }

        QQC2.Button {
            text: "Open the Settings File"
            icon.name: "document-edit"
            enabled: settings.ready
            onClicked: Qt.openUrlExternally("file://" + settings.file)
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "On the battery"
        }

        RowLayout {
            Kirigami.FormData.label: "Still image:"
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                Layout.preferredHeight: Kirigami.Units.gridUnit * 5
                color: "black"
                border.color: Kirigami.Theme.disabledTextColor

                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: page.cfg_Image
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: width * Screen.devicePixelRatio
                }
            }

            QQC2.Button {
                text: "Choose…"
                icon.name: "document-open"
                onClicked: picker.open()
            }

            QQC2.Button {
                text: "None"
                icon.name: "edit-clear"
                visible: page.cfg_Image !== ""
                onClicked: page.cfg_Image = ""
            }
        }

        QQC2.CheckBox {
            text: "Draw the screen saver on the battery as well"
            checked: page.cfg_AnimateOnBattery
            onToggled: page.cfg_AnimateOnBattery = checked
        }

        QQC2.Label {
            Layout.maximumWidth: page.wide
            text: "The still image is also shown wherever the screen saver cannot draw: where Qt Quick does not "
                + "draw with OpenGL, as on the lock screen after a crash."
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
        }
    }

    Dialogs.FileDialog {
        id: picker
        title: "Choose the Still Image"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.avif *.jxl *.bmp)", "All files (*)"]
        onAccepted: page.cfg_Image = selectedFile.toString()
    }
}
