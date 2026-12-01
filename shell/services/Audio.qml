pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default output and input only. PwObjectTracker binds just those two nodes, so other nodes cost nothing.
//
// Every change goes through here (on the dev stand: logged, not done, see Ui.live).
Singleton {
    id: root
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool ready: !!sink && sink.ready && !!sink.audio
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property string device: Ui.demo ? "Speakers" : sink ? (sink.nickname || sink.description || "") : ""
    readonly property bool bluetooth: !!sink && (sink.name || "").startsWith("bluez")
    readonly property bool headphones: bluetooth || /head|phone|buds|airpods|wh-|wf-/i.test(device)

    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool micReady: !!source && source.ready && !!source.audio
    readonly property bool micMuted: micReady ? source.audio.muted : false
    readonly property string micDevice: Ui.demo ? "Built-in microphone" : source ? (source.nickname || source.description || "") : ""

    function _dry(what) { if (!Ui.live) console.log("dev, not done: " + what); return !Ui.live; }

    function setMuted(m) { if (ready && !_dry("mute " + m)) sink.audio.muted = m; }
    function setVolume(v) { setNodeVolume(sink, v); }
    function setMicMuted(m) { if (micReady && !_dry("mic mute " + m)) source.audio.muted = m; }
    function setMicVolume(v) { setNodeVolume(source, v); }
    function setNodeMuted(n, m) { if (n && n.ready && n.audio && !_dry((n.name || "?") + " mute " + m)) n.audio.muted = m; }
    function setNodeVolume(n, v) {
        if (!n || !n.ready || !n.audio || _dry((n.name || "?") + " volume " + v.toFixed(2))) return;
        n.audio.volume = Math.max(0, Math.min(1, v));
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
}
