import QtQuick
import qs

// Small uppercase tracked label: the site's "COMPOSITOR", "SHELL".
Text {
    color: Theme.ink3
    font.family: Theme.fUi
    font.pixelSize: Theme.tLabel
    font.weight: Font.Medium
    font.capitalization: Font.AllUppercase
    font.letterSpacing: Theme.tLabel * Theme.trackLabel
    renderType: Text.NativeRendering
}
