pragma Singleton
import QtQuick
import Quickshell
import qs.services
import "pages.js" as P

// Every change made in the Settings window goes through here: it applies at once and can be taken back
// (Ctrl Z), newest first. A slider dragged through many values is one step: changes to the same key
// within a second merge.
Singleton {
    id: root
    property var _undo: []
    property int count: 0                   // steps that can be undone
    property string last: ""                // what the last step changed, for the hint

    function get(key) { return Prefs.data[key]; }
    function set(key, value, label) {
        const old = Prefs.data[key];
        if (JSON.stringify(old) === JSON.stringify(value)) return;
        const now = Date.now(), top = _undo[_undo.length - 1];
        if (!(top && top.key === key && now - top.at < 1000)) _undo.push({ key: key, old: old, at: now });
        else top.at = now;
        if (_undo.length > 100) _undo.shift();
        count = _undo.length;
        last = label && label !== key ? label : P.titleOf(key);
        Prefs.data[key] = value;
    }
    // several keys as one step ("Reset this page"): one Ctrl Z brings them all back
    function setMany(values, label) {
        const keys = Object.keys(values).filter(k => JSON.stringify(Prefs.data[k]) !== JSON.stringify(values[k]));
        if (!keys.length) return;
        _undo.push({ key: keys[0], many: keys.map(k => ({ key: k, old: Prefs.data[k] })), at: 0 });
        if (_undo.length > 100) _undo.shift();
        count = _undo.length;
        last = label;
        for (const k of keys) Prefs.data[k] = values[k];
    }
    function undo() {
        const step = _undo.pop();
        count = _undo.length;
        if (!step) return "";
        if (step.many) for (const m of step.many) Prefs.data[m.key] = m.old;
        else Prefs.data[step.key] = step.old;
        return step.key;
    }
    function forget() { _undo = []; count = 0; last = ""; }
}
