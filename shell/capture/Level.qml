import QtQuick
import qs
import qs.components

// A sound level as a small dot matrix in the spectrum's style, the last moments scrolling to the left (the
// newest column on the right). Faint while what it measures is not taken, bright when it is.
Spectrum {
    id: root
    property real level: 0
    property bool lit: true
    property var hist: []
    cols: 7; rows: 5; dotSize: 2; gap: 1
    off: 0.10
    opacity: lit ? 1 : 0.38
    Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
    onLevelChanged: {
        const h = hist.slice(1 - cols);
        while (h.length < cols - 1) h.unshift(0);
        h.push(level);
        hist = h;
        // the shader reads 64 bands and samples them per column: each column's own value at its own band
        const v = new Array(64).fill(0);
        for (let c = 0; c < cols; c++) {
            const a = Math.round((c - 0.5) / (cols - 1) * 63), b = Math.round((c + 0.5) / (cols - 1) * 63);
            for (let i = Math.max(0, a); i <= Math.min(63, b); i++) v[i] = h[c];
        }
        values = v;
    }
}
