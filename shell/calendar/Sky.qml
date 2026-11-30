pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components

// The weather now as a moving Lucide glyph: the sun's rays turn, the moon rocks under twinkling stars,
// clouds drift, rain and drizzle fall from under the cloud, snow sways down, the bolt flashes, fog slides.
// Built from the parts of the same icons the week uses (Weather.icon), so it reads as the same sign.
// `t` is the clock in seconds (WeatherView's); it moves only while that runs.
Item {
    id: sky
    property int code: 0
    property bool day: true
    property real size: 38
    property real stroke: 1.2
    property color color: Theme.ink
    property real t: 0

    implicitWidth: size
    implicitHeight: size
    readonly property real u: size / 24

    // what moves: sun · moon · partly · cloud · fog · drizzle · rain · heavy · snow · storm
    readonly property string kind: {
        const c = code;
        if (c <= 1) return day ? "sun" : "moon";
        if (c === 2) return "partly";
        if (c === 3) return "cloud";
        if (c === 45 || c === 48) return "fog";
        if (c >= 51 && c <= 57) return "drizzle";
        if (c >= 71 && c <= 77 || c === 85 || c === 86) return "snow";
        if (c === 65 || c === 67 || c === 82) return "heavy";
        if (c >= 61 && c <= 67 || c === 80 || c === 81) return "rain";
        if (c >= 95) return "storm";
        return "cloud";
    }
    readonly property bool wet: kind === "drizzle" || kind === "rain" || kind === "heavy" || kind === "snow"

    // Lucide's parts (cloud-rain's open cloud, cloud-sun's rays, …)
    readonly property string openCloud: "M4 14.899A7 7 0 1 1 15.71 8h1.79a4.5 4.5 0 0 1 2.5 8.242"
    readonly property string cloud: {
        switch (kind) {
        case "partly": return day ? "M13 22H7a5 5 0 1 1 4.9-6H13a3 3 0 0 1 0 6Z" : "M13 16a3 3 0 0 1 0 6H7a5 5 0 1 1 4.9-6z";
        case "cloud": return "M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z";
        case "storm": return "M6 16.326A7 7 0 1 1 15.71 8h1.79a4.5 4.5 0 0 1 .5 8.973";
        case "sun": case "moon": return "";
        default: return openCloud;
        }
    }

    // a slow sine, 0 → 1 → 0 over `period` seconds
    function wave(period, phase) { return 0.5 - 0.5 * Math.cos((t / period + (phase || 0)) * 2 * Math.PI); }

    // ── behind the cloud: the sun or the moon
    // clear day: the disc stays, the rays turn (a full turn in 36 s) and breathe
    Icon {
        visible: sky.kind === "sun"
        path: "M8 12A4 4 0 1 0 16 12A4 4 0 1 0 8 12Z"
        size: sky.size; stroke: sky.stroke; color: sky.color
    }
    Icon {
        visible: sky.kind === "sun"
        path: "M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"
        size: sky.size; stroke: sky.stroke; color: sky.color
        transform: [
            Scale { origin.x: 12 * sky.u; origin.y: 12 * sky.u; xScale: 0.93 + 0.09 * sky.wave(4); yScale: xScale },
            Rotation { origin.x: 12 * sky.u; origin.y: 12 * sky.u; angle: sky.t * 10 }
        ]
    }
    // clear night: the moon rocks a little; three stars twinkle in its hollow
    Icon {
        visible: sky.kind === "moon"
        name: "moon"
        size: sky.size; stroke: sky.stroke; color: sky.color
        transform: Rotation { origin.x: 12 * sky.u; origin.y: 12 * sky.u; angle: -6 + 12 * sky.wave(7) }
    }
    Repeater {
        model: sky.kind === "moon" ? [[19.5, 3.2, 0], [22.4, 7.6, 0.37], [16.6, 0.9, 0.71]] : []
        Rectangle {
            required property var modelData
            readonly property real d: sky.stroke * sky.u * (modelData[2] > 0.5 ? 1.1 : 1.4)
            x: modelData[0] * sky.u - d / 2; y: modelData[1] * sky.u - d / 2
            width: d; height: d; radius: d / 2; color: sky.color
            opacity: 0.15 + 0.85 * Math.pow(sky.wave(2.6 + modelData[2] * 1.7, modelData[2]), 2)
        }
    }
    // partly: cloud-sun's rays glimmer, cloud-moon's moon rocks
    Icon {
        visible: sky.kind === "partly" && sky.day
        path: "M15.947 12.65a4 4 0 0 0-5.925-4.128"
        size: sky.size; stroke: sky.stroke; color: sky.color
    }
    Icon {
        visible: sky.kind === "partly" && sky.day
        path: "M12 2v2M4.93 4.93l1.41 1.41M20 12h2M19.07 4.93l-1.41 1.41"
        size: sky.size; stroke: sky.stroke; color: sky.color
        opacity: 0.55 + 0.45 * sky.wave(4.5)
        transform: Scale { origin.x: 12 * sky.u; origin.y: 12 * sky.u; xScale: 0.92 + 0.1 * sky.wave(4.5); yScale: xScale }
    }
    Icon {
        visible: sky.kind === "partly" && !sky.day
        path: "M18.376 14.512a6 6 0 0 0 3.461-4.127c.148-.625-.659-.97-1.248-.714a4 4 0 0 1-5.259-5.26c.255-.589-.09-1.395-.716-1.248a6 6 0 0 0-4.594 5.36"
        size: sky.size; stroke: sky.stroke; color: sky.color
        transform: Rotation { origin.x: 16.5 * sky.u; origin.y: 8.5 * sky.u; angle: -5 + 10 * sky.wave(7) }
    }

    // ── the cloud and what comes out of it, drifting together
    Item {
        width: sky.size; height: sky.size
        visible: sky.cloud !== ""
        x: (sky.kind === "partly" || sky.kind === "cloud" ? 0.9 : 0.45) * sky.u * Math.sin(sky.t / 8 * 2 * Math.PI)
        y: sky.kind === "cloud" ? 0.35 * sky.u * Math.sin(sky.t / 5.3 * 2 * Math.PI) : 0

        Icon {
            path: sky.cloud
            size: sky.size; stroke: sky.stroke; color: sky.color
            opacity: sky.kind === "storm" ? 0.8 + 0.2 * bolt.flash : 1
        }
        // storm: dim, then two quick flashes every 4.5 s that fade out
        Icon {
            id: bolt
            visible: sky.kind === "storm"
            readonly property real f: sky.t % 4.5
            readonly property real flash: f < 0.06 ? 1 : f < 0.13 ? 0.15 : f < 0.22 ? 1 : Math.exp(-(f - 0.22) * 3)
            path: "M13 12l-3 5h4l-3 5"
            size: sky.size; stroke: sky.stroke; color: sky.color
            opacity: 0.35 + 0.65 * flash
        }
        // fog: its two lines slide against each other
        Repeater {
            model: sky.kind === "fog" ? [[7, 17, 9, 0], [9, 21, 8, 0.5]] : []
            Rectangle {
                required property var modelData
                readonly property real h: sky.stroke * sky.u
                x: (modelData[0] + 1.3 * Math.sin((sky.t / 6 + modelData[3]) * 2 * Math.PI)) * sky.u - h / 2
                y: modelData[1] * sky.u - h / 2
                width: modelData[2] * sky.u + h; height: h; radius: h / 2; color: sky.color
                opacity: 0.6 + 0.4 * sky.wave(6, modelData[3] + 0.25)
            }
        }
        // drops and flakes: [lane x, phase]; each falls from inside the cloud and fades as it leaves the box
        Repeater {
            model: {
                switch (sky.kind) {
                case "drizzle": return [[8, 0], [8, 0.5], [12, 0.27], [12, 0.77], [16, 0.12], [16, 0.62]];
                case "rain":    return [[8, 0], [12, 0.38], [16, 0.7]];
                case "heavy":   return [[8, 0], [8, 0.5], [12, 0.3], [12, 0.8], [16, 0.15], [16, 0.65]];
                case "snow":    return [[8, 0], [8, 0.5], [12, 0.28], [12, 0.78], [16, 0.12], [16, 0.6]];
                default:        return [];
                }
            }
            Rectangle {
                id: drop
                required property var modelData
                readonly property bool flake: sky.kind === "snow"
                readonly property real len: sky.kind === "drizzle" ? 1.9 : flake ? 0 : sky.kind === "heavy" ? 4.5 : 3.6
                readonly property real speed: sky.kind === "drizzle" ? 0.55 : flake ? 0.27 : sky.kind === "heavy" ? 1.3 : 0.95
                readonly property real y0: flake ? 14.5 : 13
                readonly property real y1: flake ? 22.8 : 23.5
                readonly property real k: ((sky.t * speed + modelData[1]) % 1 + 1) % 1
                readonly property real w: sky.stroke * sky.u * (flake ? 1.3 : 1)
                width: w; height: Math.max(w, len * sky.u); radius: w / 2; color: sky.color
                x: (modelData[0] + (flake ? 0.75 * Math.sin((sky.t * 0.9 + modelData[1] * 3) * 2 * Math.PI / 3) : 0)) * sky.u - w / 2
                y: (y0 + k * (y1 - y0)) * sky.u - height / 2
                opacity: Math.min(1, 1.7 * Math.sin(Math.PI * k))
            }
        }
    }
}
