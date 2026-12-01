import QtQuick
import qs

// Panel: flat surface, hairline border, film grain, corner ticks. Children go on top of the grain.
Rectangle {
    id: root
    // closing plays the opening backwards (components/Reverse): panels whose words type set
    // `leaving: !lazy.shown`, animate their own fade and drop on `gone` (and `out`: which way it is going), and
    // hand the keyboard and the pointer back while leaving
    property bool leaving: false
    readonly property Reverse reverse: Reverse { leaving: root.leaving }
    readonly property bool gone: reverse.gone
    readonly property bool out: reverse.out

    color: Theme.base
    border.width: Theme.hair
    border.color: Theme.ink4
    Grain { opacity: 0.06 }
    Ticks {}
}
