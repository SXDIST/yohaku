import QtQuick
import qs

// Panel: flat surface, hairline border, film grain, corner ticks. Children go on top of the grain.
Rectangle {
    color: Theme.base
    border.width: Theme.hair
    border.color: Theme.ink4
    Grain { opacity: 0.06 }
    Ticks {}
}
