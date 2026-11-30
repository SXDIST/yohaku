import QtQuick

// A ListView that scrolls like Scroll: the wheel glides (SmoothWheel), the ends stop hard.
// Use it instead of ListView everywhere in the shell; dev/lint.sh flags a bare one.
// scrollBy(d) / scrollTo(y) glide too (keys).
ListView {
    id: root
    property alias notch: wheel.notch   // one wheel notch, px
    function scrollBy(d) { wheel.glideBy(d); }
    function scrollTo(y) { wheel.glideTo(y); }
    boundsBehavior: Flickable.StopAtBounds
    SmoothWheel { id: wheel; flick: root }
}
