import QtQuick
import qs

// One of the two images the wallpaper takes turns with (wallpaper/Wallpaper): shown while it is the current
// one and no curtain runs; otherwise only the curtain's shader reads it.
Image {
    required property var host
    required property int index
    property bool photo: false
    anchors.fill: parent
    visible: index === host.cur && !host.turning
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false
    smooth: photo               // the dither is pixel art: nearest filtering keeps the dots square
    // a photo is decoded at the screen's size, not its own (a 6000 px picture would be ~100 MB)
    sourceSize: photo ? Qt.size(host.width * host.dpr, host.height * host.dpr) : undefined
    // the very first one fades in; later ones come with the curtain
    opacity: status === Image.Ready ? 1 : 0
    Behavior on opacity { enabled: !host.turning; NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
    readonly property real aspect: implicitHeight > 0 ? implicitWidth / implicitHeight : 0
    onStatusChanged: host.arrived(index)
}
