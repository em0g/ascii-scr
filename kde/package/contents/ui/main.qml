// The wallpaper as Plasma loads it: on the lock screen (kscreenlocker_greet), or on the desktop.
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    Saver {
        anchors.fill: parent
        image: root.configuration.Image
        animateOnBattery: root.configuration.AnimateOnBattery
    }
}
