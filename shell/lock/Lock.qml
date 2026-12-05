pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs
import qs.services

// Session lock (ext-session-lock) and idle. Nothing of the lock screen exists until the session locks;
// after unlocking it is destroyed again. One password buffer and one PAM conversation are shared by
// the surfaces on every output.
//
// Idle (Settings → Lock & power): lock after 10 min, monitors off a minute later (niri wakes them on
// input), no sleep by default; the screens dim 20 s before the lock. Apps that inhibit idle (video, games) are respected. Disabled on the dev stand.
Scope {
    id: root
    // on battery, Settings → Power's own times (−1 / −2: the same as on mains)
    readonly property bool onBattery: UPower.onBattery
    readonly property int lockAfter: onBattery && Prefs.data.lockAfterBat >= 0 ? Prefs.data.lockAfterBat : Prefs.lockAfter
    readonly property int screenOffAfter: onBattery && Prefs.data.screenOffBat > -2 ? Prefs.data.screenOffBat : Prefs.screenOffAfter
    readonly property int suspendAfter: onBattery && Prefs.data.suspendAfterBat >= 0 ? Prefs.data.suspendAfterBat : Prefs.suspendAfter
    // also not while a game is open: a gamepad is no input to niri (Settings → Games)
    readonly property bool idleOn: !Ui.dev && !Ui.awake && !Games.holdAwake

    // 20 s before it locks the screens dim, slowly; any input brings them back (Settings → Dim first)
    IdleMonitor {
        id: dimIdle
        enabled: root.idleOn && !Ui.locked && Prefs.dimFirst && root.lockAfter > 0
        timeout: Math.max(1, root.lockAfter * 60 - 20)
        respectInhibitors: true
    }
    LazyLoader {
        active: dimIdle.isIdle && !Ui.locked
        Variants {
            model: Quickshell.screens
            PanelWindow {
                required property var modelData
                screen: modelData
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                mask: Region {}
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "yohaku-dim"
                Rectangle {
                    anchors.fill: parent; color: "black"; opacity: 0
                    NumberAnimation on opacity { to: 0.55; duration: 4000; easing.type: Easing.InOutQuad }
                }
            }
        }
    }
    IdleMonitor {
        enabled: root.idleOn && !Ui.locked && root.lockAfter > 0
        timeout: Math.max(1, root.lockAfter) * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Ui.lock(true)
    }
    // counted from the lock (or from 10 min idle when it never locks by itself)
    IdleMonitor {
        enabled: root.idleOn && root.screenOffAfter >= 0
        timeout: Math.max(10, ((root.lockAfter > 0 ? root.lockAfter : 10) + root.screenOffAfter) * 60)
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Niri.action("PowerOffMonitors")
    }
    IdleMonitor {
        enabled: root.idleOn && root.suspendAfter > 0
        timeout: Math.max(1, root.suspendAfter) * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Ui.suspend()
    }

    LazyLoader {
        active: Ui.locked

        Scope {
            id: session
            property string buffer: ""
            property string message: ""         // what PAM or we have to say, under the line
            property bool failed: false
            property bool busy: pam.active
            property bool leaving: false        // fading out before the lock is released

            // dev stand: YOHAKU_LOCK_TEST=permit|deny swaps in dev/pam/yohaku-<value>, nothing else does
            readonly property string test: Ui.dev ? Quickshell.env("YOHAKU_LOCK_TEST") : ""

            // Settings → Lock screen → Unlock without a password: for a few seconds after an idle lock,
            // any key or click lets you back in (you were just looking away)
            readonly property bool graceOn: Ui.lockedByIdle && Prefs.data.lockGrace > 0
            property bool inGrace: graceOn
            Timer { running: session.graceOn; interval: Math.max(0, Ui.lockedAt + Prefs.data.lockGrace * 1000 - Date.now()); onTriggered: session.inGrace = false }
            function wake() { if (inGrace && !leaving) { leaving = true; release.start(); } }

            function submit() {
                if (pam.active || leaving || buffer === "") return;
                failed = false; message = "";
                if (!pam.start()) { failed = true; message = "Couldn’t start authentication."; buffer = ""; }
            }

            PamContext {
                id: pam
                configDirectory: session.test === "permit" || session.test === "deny" ? Quickshell.shellDir + "/../dev/pam" : "/etc/pam.d"
                config: session.test === "permit" || session.test === "deny" ? "yohaku-" + session.test : "login"
                onPamMessage: {
                    if (responseRequired) respond(session.buffer);
                    else if (message) session.message = message;
                }
                onCompleted: result => {
                    if (result === PamResult.Success) { session.leaving = true; release.start(); }
                    else {
                        session.failed = true;
                        if (!session.message) session.message = result === PamResult.MaxTries ? "Too many attempts. Wait a little." : "Wrong password.";
                    }
                    session.buffer = "";
                }
                onError: err => { session.failed = true; session.message = "Authentication failed: " + PamError.toString(err); session.buffer = ""; }
            }

            // a fingerprint, alongside the password (fprintd; session/pam/yohaku-fingerprint)
            readonly property bool finger: Prefs.data.lockFinger && session.test === ""
            property string fingerSays: ""
            PamContext {
                id: fingerPam
                configDirectory: Quickshell.shellDir + "/../session/pam"
                config: "yohaku-fingerprint"
                onPamMessage: if (message) session.fingerSays = message
                onCompleted: result => {
                    if (result === PamResult.Success && !session.leaving) { session.leaving = true; release.start(); }
                    else if (!session.leaving) retry.restart();      // a wrong finger: listen again
                }
                onError: err => session.fingerSays = ""
            }
            Timer { id: retry; interval: 1500; onTriggered: if (session.finger) fingerPam.start() }
            Component.onCompleted: if (finger) fingerPam.start()

            // let the fade finish, then hand the session back and destroy everything
            Timer { id: release; interval: Theme.mBase; onTriggered: { lock.locked = false; Qt.callLater(() => Ui.locked = false); } }

            WlSessionLock {
                id: lock
                locked: true
                LockSurface { session: session }
            }
        }
    }
}
