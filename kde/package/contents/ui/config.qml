// The settings page: System Settings > Screen Locking > Appearance, or the desktop's
// wallpaper settings. First the screen saver's own settings, the same as the asciiss program
// reads, which are saved at once, as in the options on the Mac; then what Plasma keeps for
// this wallpaper (cfg_), which is saved with Apply. The engine says what each of its own
// settings is called, what it does and how far it goes, so only their keys are named here.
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
    /// Goes up when many settings change at once, as with a profile, so that every control
    /// reads its own again.
    property int revision: 0
    /// Goes up whenever a setting is saved, for what depends on the others.
    property int saved: 0

    /// What the engine says about a setting: its kind, label, help and whether it is
    /// enabled, and a slider's min, max and step.
    function about(key) {
        const info = {};
        for (const line of settings.get("about:" + key).split("\n")) {
            const tab = line.indexOf("\t");
            if (tab > 0) {
                info[line.slice(0, tab)] = line.slice(tab + 1);
            }
        }
        return info;
    }

    spacing: Kirigami.Units.largeSpacing

    AsciiSS.SaverSettings {
        id: settings
        onChanged: {
            page.saved++;
            preview.reload();
        }
    }

    /// A number between two ends, saved while it is dragged, so that the preview follows.
    component SliderSetting: RowLayout {
        id: number

        required property string key
        readonly property var info: {
            page.saved;
            page.revision;
            return page.about(key);
        }

        // to the slider's step, or a hundredth of the way when it has none (and no tick marks)
        function written(value) {
            const step = slider.stepSize || (slider.to - slider.from) / 100;
            const stepped = slider.from + Math.round((value - slider.from) / step) * step;
            return String(Math.round(stepped * 1000) / 1000);
        }

        function save() {
            settings.set(key, written(slider.value));
        }

        Kirigami.FormData.label: (info.label || key) + ":"
        enabled: settings.ready && info.enabled !== "0"
        spacing: Kirigami.Units.smallSpacing

        QQC2.Slider {
            id: slider
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            from: Number(number.info.min || 0)
            to: Number(number.info.max || 1)
            stepSize: Number(number.info.step) || 0
            snapMode: stepSize > 0 ? QQC2.Slider.SnapAlways : QQC2.Slider.NoSnap
            value: {
                page.revision;
                return Number(settings.get(number.key)) || 0;
            }
            onMoved: saving.restart()
            onPressedChanged: {
                if (!pressed) {
                    saving.stop();
                    number.save();
                }
            }
            QQC2.ToolTip.text: number.info.help || ""
            QQC2.ToolTip.visible: hovered && QQC2.ToolTip.text !== ""
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }

        QQC2.Label {
            Layout.minimumWidth: Kirigami.Units.gridUnit * 3
            text: settings.ready ? settings.get("text:" + number.key + "=" + number.written(slider.value)) : ""
            color: Kirigami.Theme.disabledTextColor
        }

        Timer {
            id: saving
            interval: 150
            onTriggered: number.save()
        }
    }

    /// One of a few.
    component ChoiceSetting: QQC2.ComboBox {
        id: choice

        required property string key
        readonly property var info: {
            page.saved;
            page.revision;
            return page.about(key);
        }

        function read() {
            currentIndex = indexOfValue(settings.get(key));
        }

        Kirigami.FormData.label: (info.label || key) + ":"
        enabled: settings.ready && info.enabled !== "0"
        textRole: "text"
        valueRole: "value"
        model: settings.list("choices:" + key)
        Component.onCompleted: read()
        onActivated: settings.set(key, currentValue)
        QQC2.ToolTip.text: info.help || ""
        QQC2.ToolTip.visible: hovered && QQC2.ToolTip.text !== ""
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

        Connections {
            target: page
            function onRevisionChanged() {
                choice.read();
            }
        }
    }

    /// On or off.
    component ToggleSetting: QQC2.CheckBox {
        id: toggle

        required property string key
        readonly property var info: {
            page.saved;
            page.revision;
            return page.about(key);
        }

        text: info.label || key
        enabled: settings.ready
        checked: {
            page.revision;
            return settings.get(key) === "1";
        }
        onToggled: settings.set(key, checked ? "1" : "0")
        QQC2.ToolTip.text: info.help || ""
        QQC2.ToolTip.visible: hovered && QQC2.ToolTip.text !== ""
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    /// A color, from the color dialog.
    component ColorSetting: QQC2.Button {
        id: swatch

        required property string key
        readonly property var info: {
            page.saved;
            page.revision;
            return page.about(key);
        }
        readonly property color current: {
            page.revision;
            return settings.get(key) || "black";
        }

        Kirigami.FormData.label: (info.label || key) + ":"
        enabled: settings.ready && info.enabled !== "0"
        implicitWidth: Kirigami.Units.gridUnit * 4
        onClicked: dialog.open()
        QQC2.ToolTip.text: info.help || ""
        QQC2.ToolTip.visible: hovered && QQC2.ToolTip.text !== ""
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

        contentItem: Rectangle {
            implicitHeight: Kirigami.Units.gridUnit
            radius: 3
            color: swatch.current
            border.color: Kirigami.Theme.disabledTextColor
        }

        Dialogs.ColorDialog {
            id: dialog
            title: swatch.info.label || swatch.key
            selectedColor: swatch.current
            onAccepted: {
                if (settings.set(swatch.key, String(selectedColor).slice(0, 7).toUpperCase())) {
                    page.revision++;
                }
            }
        }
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
            Kirigami.FormData.label: "Shader:"
            enabled: settings.ready
            textRole: "text"
            valueRole: "value"
            model: settings.list("shaders")
            Component.onCompleted: currentIndex = indexOfValue(settings.get("shadertoy.shader"))
            onActivated: settings.set("shadertoy.shader", currentValue)
        }

        ToggleSetting {
            key: "shadertoy.rotate"
            text: "Show all shaders in turn"
        }

        ToggleSetting {
            key: "reef.hud"
            text: "Status line on the reef"
        }

        ChoiceSetting {
            key: "tube.fps"
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "The picture tube"
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: "Profile:"
            enabled: settings.ready
            textRole: "text"
            valueRole: "value"
            model: [{ value: "", text: "As it is" }].concat(settings.list("profiles"))
            onActivated: {
                if (currentValue !== "" && settings.set("profile", currentValue)) {
                    page.revision++;
                }
            }
        }

        QQC2.Label {
            Layout.maximumWidth: page.wide
            text: "A profile sets everything below at once, as the settings of cool-retro-term do. Hold the "
                + "pointer over a setting to see what it does."
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Effects"
        }

        SliderSetting { key: "tube.bloom" }
        SliderSetting { key: "tube.burnIn" }
        SliderSetting { key: "tube.staticNoise" }
        SliderSetting { key: "tube.jitter" }
        SliderSetting { key: "tube.glowLine" }
        SliderSetting { key: "tube.flickering" }
        SliderSetting { key: "tube.horizontalSync" }
        SliderSetting { key: "tube.rgbShift" }
        SliderSetting { key: "tube.ambientLight" }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Screen"
        }

        SliderSetting { key: "tube.brightness" }
        SliderSetting { key: "tube.contrast" }
        ChoiceSetting { key: "tube.rasterization" }
        SliderSetting { key: "tube.frameSize" }
        SliderSetting { key: "tube.frameShininess" }
        SliderSetting { key: "tube.margin" }
        SliderSetting { key: "tube.radius" }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Colors"
        }

        SliderSetting { key: "tube.chroma" }
        SliderSetting { key: "tube.saturation" }
        ColorSetting { key: "tube.fontColor" }
        ColorSetting { key: "tube.backgroundColor" }
        ColorSetting { key: "tube.frameColor" }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Characters"
        }

        SliderSetting { key: "tube.fontScaling" }
        SliderSetting { key: "tube.fontWidth" }
        SliderSetting { key: "tube.lineSpacing" }
        ToggleSetting { key: "tube.pixelFont" }

        QQC2.Label {
            Layout.maximumWidth: page.wide
            text: "All of these are saved at once, to the settings file that the asciiss program reads too. "
                + "The font and the rest are there, and there you can save profiles of your own, as "
                + "[profiles/Name]."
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
