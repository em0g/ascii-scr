// The wallpaper in a window, as the lock screen draws it, without locking anything (make
// preview). b: as on the battery, and back; s: a picture of the window in preview.png
// beside this file; Esc or q: close. After -- on the command line:
//
//   --image file:///path/still.jpg   the still image
//   --battery                        as on the battery
//   --fullscreen
//   --snap out.png 6                 a picture of the window after 6 seconds, then close
import QtQuick
import QtQuick.Window
import "package/contents/ui"

Window {
    id: window

    property bool pretendBattery: has("--battery")
    readonly property string snapPath: after("--snap", 1)
    readonly property real snapAfter: parseFloat(after("--snap", 2)) || 5

    function has(flag) {
        return Qt.application.arguments.indexOf(flag) >= 0;
    }

    function after(flag, n) {
        const args = Qt.application.arguments;
        const i = args.indexOf(flag);
        return i >= 0 && i + n < args.length ? args[i + n] : "";
    }

    function snap(path) {
        window.contentItem.grabToImage(result => {
            result.saveToFile(path);
            console.log("wrote", path, "-", saver.status);
            if (window.snapPath !== "") {
                Qt.quit();
            }
        });
    }

    width: 1024
    height: 640
    visible: true
    visibility: has("--fullscreen") ? Window.FullScreen : Window.Windowed
    color: "black"
    title: "ASCII Screen Saver: " + saver.status

    Saver {
        id: saver
        anchors.fill: parent
        focus: true
        image: window.after("--image", 1)
        onBattery: window.pretendBattery
        onStatusChanged: console.log("status:", status)

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_B) {
                window.pretendBattery = !window.pretendBattery;
            } else if (event.key === Qt.Key_S) {
                window.snap(Qt.resolvedUrl("preview.png").toString().replace("file://", ""));
            } else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                Qt.quit();
            }
        }
    }

    Timer {
        running: window.snapPath !== ""
        interval: window.snapAfter * 1000
        onTriggered: window.snap(window.snapPath)
    }
}
