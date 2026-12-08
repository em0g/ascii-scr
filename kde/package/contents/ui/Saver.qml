// The wallpaper itself, for the lock screen and the desktop (main.qml), the settings page's
// preview (config.qml) and the preview window (../../../preview.qml): the screen saver drawn
// live, and the still image wherever it is not drawn. That is on the battery, where Qt Quick
// does not draw with OpenGL (the lock screen falls back to software rendering after a
// crash, and so after one never tries again), and when the engine gives up.
import QtQuick
import "../lib" as AsciiSS

Item {
    id: saver

    /// Shown wherever the screen saver is not.
    property url image
    /// Draw on the battery as well.
    property bool animateOnBattery: false
    /// Drawn small, as a preview.
    property bool thumbnail: false
    /// Whether the computer runs on its battery; the preview window pretends.
    property bool onBattery: power.onBattery

    readonly property bool openGL: GraphicsInfo.api === GraphicsInfo.OpenGL
    readonly property bool wanted: openGL && (animateOnBattery || !onBattery) && !gaveUp
    /// Frames are coming.
    readonly property bool live: view.item !== null && view.item.running
    /// What it is doing, in words, for the settings page.
    readonly property string status: {
        if (GraphicsInfo.api === GraphicsInfo.Unknown) return "Starting";
        if (!openGL) return "Qt Quick does not draw with OpenGL here, so the still image is shown";
        if (gaveUp) return "The screen saver gave up (" + why + "), so the still image is shown";
        if (onBattery && !animateOnBattery) return "On the battery: the still image is shown";
        return live ? "Running" : "Starting";
    }

    property bool gaveUp: false
    property string why

    /// The settings were changed: the next frame is drawn with them.
    function reload() {
        if (view.item) {
            view.item.reload();
        }
    }

    AsciiSS.PowerSource {
        id: power
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    Loader {
        id: view
        anchors.fill: parent
        active: saver.wanted
        sourceComponent: AsciiSS.SaverView {
            id: engine
            thumbnail: saver.thumbnail
            onFailedChanged: {
                if (engine.failed) {
                    saver.why = engine.status;
                    saver.gaveUp = true;
                }
            }
        }
    }

    // over the screen saver until its first frame is drawn
    Image {
        anchors.fill: parent
        visible: !saver.live
        source: saver.image
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
    }
}
