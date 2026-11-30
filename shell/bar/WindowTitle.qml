import QtQuick
import qs
import qs.services

// Title of the focused window. Cross-fades only when focus moves to another window;
// a title that changes in place (terminal, browser tab) just updates, no animation.
Text {
    id: root
    property int shownId: Niri.focusedWindowId
    text: Niri.focusedTitle
    color: Theme.ink2
    font.family: Theme.fUi
    font.pixelSize: Theme.px(12.5)
    elide: Text.ElideRight
    renderType: Text.NativeRendering

    Connections {
        target: Niri
        function onFocusedWindowIdChanged() { fade.restart(); }
    }
    SequentialAnimation {
        id: fade
        NumberAnimation { target: root; property: "opacity"; to: 0; duration: 70; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "opacity"; to: 1; duration: Theme.mFast; easing.type: Easing.OutCubic }
    }
}
