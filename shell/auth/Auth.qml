pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The session's polkit agent: when a program asks for an administrator's password (pkexec, Settings → Storage
// looking at the whole disk, a package manager, systemctl), this is where it is asked. One panel in the middle
// of the focused screen, over everything but the lock: what wants the rights, the command when there is one,
// and a password line that writes the Iroha poem instead of dots, a brushed kana a key (components/Iroha).
// ↵ answers, Esc says no; a wrong password lets the kana go and asks again.
//
// The agent (auth/Agent.qml, Quickshell's PolkitAgent) lives as long as the shell; polkitd lets one agent hold
// a login session, so another one already there (started by another desktop's units) keeps it and this one
// tries again later. install.sh keeps the usual ones from starting while a Yohaku session runs
// (session/no-agent.conf). The panel itself exists only while a request is open.
//
// Dev stand: never the real agent (it would take the slot of the session the stand runs in) unless
// YOHAKU_LIVE=1. YOHAKU_POLKIT_TEST=permit|deny gives a pretend request instead: `ipc authTest [MESSAGE]`
// opens it, and any password is taken (permit) or refused (deny).
Scope {
    id: root

    // ── the agent ───────────────────────────────────────────────────
    readonly property string test: Ui.dev ? (Quickshell.env("YOHAKU_POLKIT_TEST") || "") : ""
    readonly property bool real: Ui.live && test === ""
    LazyLoader {
        id: agentLoader
        active: root.real
        source: Qt.resolvedUrl("Agent.qml").toString()
    }
    readonly property var agent: agentLoader.item
    readonly property bool registered: !!agent && agent.isRegistered
    // another agent holds the session: ask again in 5 s, 15 s, then every minute (one D-Bus call each)
    property int tries: 0
    onRegisteredChanged: if (registered) tries = 0
    Timer {
        running: root.real && !root.registered
        repeat: true
        interval: [5000, 15000, 60000][Math.min(root.tries, 2)]
        onTriggered: {
            root.tries++;
            agentLoader.active = false;
            Qt.callLater(() => agentLoader.active = Qt.binding(() => root.real));
        }
    }

    // the request on screen: the agent's, or the stand's pretend one
    readonly property var flow: real ? (agent && agent.isActive ? agent.flow : null) : (fake.on ? fake : null)
    // a popup holding the keyboard goes; Settings, a menu or the screenshot overlay stay under it and let go
    onFlowChanged: if (flow) Ui.close()
    Binding { target: Ui; property: "auth"; value: lazy.want }

    function pretend(message) { if (test !== "") fake.start(message); }
    QtObject {
        id: fake
        property bool on: false
        property string message: ""
        readonly property string actionId: "org.freedesktop.policykit.exec"
        readonly property var identities: []
        readonly property var selectedIdentity: ({ displayName: Ui.demo ? "mira" : (Quickshell.env("USER") || "") })
        property bool isResponseRequired: false
        readonly property string inputPrompt: "Password: "
        readonly property bool responseVisible: false
        property string supplementaryMessage: ""
        property bool supplementaryIsError: false
        signal authenticationFailed()
        function start(m) {
            message = m || "Authentication is needed to run `/usr/bin/ncdu -0 -x --exclude-kernfs -o- /' as the super user";
            supplementaryMessage = ""; isResponseRequired = true; on = true;
        }
        function submit(v) { isResponseRequired = false; fakeCheck.restart(); }
        function cancelAuthenticationRequest() { fakeCheck.stop(); isResponseRequired = false; on = false; }
    }
    Timer {
        id: fakeCheck
        interval: 900
        onTriggered: {
            if (root.test === "permit") { fake.isResponseRequired = false; fake.on = false; return; }
            fake.authenticationFailed(); fake.isResponseRequired = true;
        }
    }

    // ── the panel ───────────────────────────────────────────────────
    Lazy {
        id: lazy
        exitMs: Math.round(500 * Theme._m) + Theme.mSlow
        want: !!root.flow && !Ui.locked

        PanelWindow {
            id: win
            screen: Ui.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "yohaku-auth"
            WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
            mask: panel.leaving ? passThrough : null
            property Region passThrough: Region {}

            readonly property var flow: root.flow
            // what the request says, kept while the panel leaves (a finished request's flow is gone by then)
            property string message: ""
            property string actionId: ""
            property string who: ""
            function hold() {
                if (!flow) return;
                message = flow.message || "";
                actionId = flow.actionId || "";
                const id = flow.selectedIdentity;
                who = id && id.displayName ? id.displayName : "";
            }
            onFlowChanged: hold()
            Component.onCompleted: hold()

            // pkexec says "… to run `COMMAND' as the super user": the command goes in a block of its own
            readonly property var cmd: {
                const m = /^([\s\S]*?)[`‘]([\s\S]*)['’]([\s\S]*)$/.exec(message);
                return m ? { before: m[1], line: m[2], after: m[3] } : null;
            }
            readonly property string headline: {
                if (!cmd) return message;
                const b = cmd.before.trim(), a = cmd.after.trim();
                if (/ to run$/.test(b)) return b + " this command" + (a ? " " + a : "") + ".";
                return (b + " … " + a).trim();
            }

            // several accounts may answer (more than one administrator): a click on the name goes to the next
            readonly property int idCount: flow && flow.identities ? flow.identities.length : 0
            function nextIdentity() {
                if (!flow || idCount < 2) return;
                const ids = flow.identities;
                let at = 0;
                for (let i = 0; i < idCount; i++) if (ids[i] === flow.selectedIdentity) at = i;
                flow.selectedIdentity = ids[(at + 1) % idCount];
                hold();
            }

            // the answer
            property bool sent: false                   // a password went out and nothing came back yet
            property bool wrong: false
            readonly property bool asking: !!flow && flow.isResponseRequired
            readonly property bool busy: sent && !asking
            onAskingChanged: if (asking) sent = false
            function submit() {
                if (!asking || panel.leaving) return;
                wrong = false; sent = true;
                flow.submit(input.text);
            }
            function cancel() {
                if (flow) flow.cancelAuthenticationRequest();
            }
            Connections {
                target: win.flow
                ignoreUnknownSignals: true
                function onAuthenticationFailed() { win.wrong = true; win.sent = false; input.text = ""; }
            }
            readonly property string status: {
                const f = flow;
                if (f && f.supplementaryMessage && (f.supplementaryIsError || !wrong)) return f.supplementaryMessage;
                if (wrong) return "Wrong password. Try again.";
                return busy ? "Checking…" : "";
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.scrim
                opacity: panel.gone ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent; onClicked: input.forceActiveFocus() }   // a stray click says nothing
            }

            Panel {
                id: panel
                leaving: !lazy.shown
                width: Theme.px(600)
                height: col.implicitHeight
                x: Math.round((parent.width - width) / 2)
                y: Math.round((parent.height - height) / 2) + (panel.gone ? Theme.px(10) : 0)
                opacity: panel.gone ? 0 : 1
                Behavior on y { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } }
                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent; onClicked: input.forceActiveFocus() }

                Column {
                    id: col
                    width: parent.width

                    // ── head: what this is, for whom ────────────────────
                    Item {
                        width: parent.width; height: Theme.px(48)
                        TypeOn {
                            x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter
                            label: true; to: "Authentication"; delay: 40; step: 30
                            color: Theme.ink
                        }
                        Text {
                            anchors { right: kanji.left; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
                            visible: win.who !== ""
                            text: "as " + win.who + (win.idCount > 1 ? "  ⇄" : "")
                            color: whoHit.containsMouse ? Theme.ink : Theme.ink3
                            font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                            renderType: Text.NativeRendering
                            MouseArea { id: whoHit; anchors.fill: parent; anchors.margins: -8; enabled: win.idCount > 1
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.nextIdentity() }
                        }
                        Text {
                            id: kanji
                            anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                            text: "鍵"; color: Theme.ink3
                            font.family: Theme.fCjk; font.pixelSize: Theme.px(15)
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                    }

                    // ── body: what asks, the password line, the answer ──
                    Column {
                        x: Theme.px(28)
                        width: parent.width - 2 * x
                        topPadding: Theme.px(26); bottomPadding: Theme.px(26)

                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: win.headline
                            color: Theme.ink
                            font.family: Theme.fDisplay; font.pixelSize: Theme.px(21); font.weight: Font.Light
                            lineHeight: 1.12
                        }
                        // the command, whole (up to six lines): what will run with the rights you give
                        Item { visible: !!win.cmd; width: 1; height: Theme.px(16) }
                        Rectangle {
                            visible: !!win.cmd
                            width: parent.width; height: cmdText.implicitHeight + Theme.px(24)
                            color: Theme.bg
                            border.width: 1; border.color: Theme.ink4
                            Text {
                                x: Theme.px(14); y: Theme.px(12)
                                text: "$"; color: Theme.ink3
                                font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
                                renderType: Text.NativeRendering
                            }
                            Text {
                                id: cmdText
                                x: Theme.px(34); y: Theme.px(12)
                                width: parent.width - x - Theme.px(14)
                                text: win.cmd ? win.cmd.line : ""
                                textFormat: Text.PlainText
                                wrapMode: Text.WrapAnywhere; maximumLineCount: 6; elide: Text.ElideRight
                                color: Theme.ink
                                font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
                                lineHeight: 1.15
                                renderType: Text.NativeRendering
                            }
                        }
                        Item { visible: win.actionId !== ""; width: 1; height: Theme.px(12) }
                        Text {
                            visible: win.actionId !== ""
                            width: parent.width; elide: Text.ElideMiddle
                            text: win.actionId
                            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
                            renderType: Text.NativeRendering
                        }

                        Item { width: 1; height: Theme.px(30) }
                        // the password line, as on the lock screen but written in kana: a caret, the layout; the underline
                        // turns the signal colour while a failure is on screen and runs while polkit checks
                        Item {
                            width: parent.width; height: Theme.px(16)
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: win.flow && win.flow.inputPrompt ? win.flow.inputPrompt.replace(/[:：]\s*$/, "") : "Password"
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: Niri.layoutShort
                                color: Theme.ink3
                                font.family: Theme.fMono; font.pixelSize: Theme.px(11.5); font.letterSpacing: Theme.px(11.5) * 0.06
                                renderType: Text.NativeRendering
                            }
                        }
                        Item {
                            id: line
                            width: parent.width; height: Theme.px(46)
                            readonly property bool plain: !!win.flow && win.flow.responseVisible
                            // the password writes the Iroha poem, a kana a key (components/Iroha); a response
                            // polkit says may be seen (not a password) shows as typed
                            Iroha {
                                id: iroha
                                visible: !line.plain
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: -Theme.px(3)
                                width: parent.width - Theme.px(24)
                                count: input.text.length
                                hush: win.busy
                            }
                            Text {
                                id: plainText
                                visible: line.plain
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - Theme.px(24); elide: Text.ElideLeft
                                text: input.text
                                color: Theme.ink
                                font.family: Theme.fMono; font.pixelSize: Theme.px(15)
                                textFormat: Text.PlainText
                            }
                            // the caret glides after what is written
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: -Theme.px(3)
                                x: (line.plain ? Math.min(plainText.contentWidth, plainText.width) : iroha.end) + Theme.px(line.plain ? 4 : 2)
                                Behavior on x { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
                                width: 1; height: Theme.px(22); color: Theme.ink
                                visible: win.asking && !panel.leaving
                                SequentialAnimation on opacity {
                                    running: win.asking && !panel.leaving
                                    loops: Animation.Infinite
                                    PauseAnimation { duration: 600 }
                                    NumberAnimation { to: 0; duration: 1 }
                                    PauseAnimation { duration: 500 }
                                    NumberAnimation { to: 1; duration: 1 }
                                }
                            }
                            Rectangle {
                                id: under
                                anchors.bottom: parent.bottom
                                width: parent.width; height: 1
                                color: win.wrong ? Theme.signal : Theme.ink2
                                Behavior on color { ColorAnimation { duration: Theme.mBase } }
                                clip: true
                                Rectangle {
                                    visible: win.busy
                                    width: parent.width * 0.22; height: 1; color: Theme.ink
                                    NumberAnimation on x { running: win.busy; loops: Animation.Infinite; from: -under.width * 0.22; to: under.width; duration: 900; easing.type: Easing.InOutCubic }
                                }
                            }
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            topPadding: Theme.px(10)
                            height: Math.max(implicitHeight, Theme.px(10 + 16))
                            text: win.status
                            color: win.wrong || (win.flow && win.flow.supplementaryIsError) ? Theme.ink2 : Theme.ink3
                            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        }

                        Item { width: 1; height: Theme.px(18) }
                        // Authenticate: the one bone button; Cancel beside it
                        Row {
                            spacing: Theme.px(10)
                            Rectangle {
                                id: okBtn
                                readonly property bool can: win.asking
                                width: Theme.px(150); height: Theme.px(34)
                                color: !can ? "transparent" : okHit.pressed ? Qt.darker(Theme.ink, 1.12) : okHit.containsMouse ? Qt.lighter(Theme.ink, 1.06) : Theme.ink
                                border.width: can ? 0 : 1; border.color: Theme.ink4
                                scale: okHit.pressed ? 0.98 : 1
                                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                Behavior on scale { NumberAnimation { duration: Theme.mFast } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Authenticate"
                                    color: okBtn.can ? Theme.base : Theme.ink3
                                    font.family: Theme.fUi; font.pixelSize: Theme.tLabel; font.weight: Font.DemiBold
                                    font.capitalization: Font.AllUppercase; font.letterSpacing: Theme.tLabel * 0.18
                                }
                                MouseArea { id: okHit; anchors.fill: parent; enabled: okBtn.can; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: win.submit() }
                            }
                            Rectangle {
                                width: Theme.px(104); height: Theme.px(34)
                                color: cancelHit.pressed ? Theme.press : cancelHit.containsMouse ? Theme.hover : "transparent"
                                border.width: 1; border.color: cancelHit.containsMouse ? Theme.ink3 : Theme.ink4
                                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: cancelHit.containsMouse ? Theme.ink : Theme.ink2
                                    font.family: Theme.fUi; font.pixelSize: Theme.tLabel; font.weight: Font.Medium
                                    font.capitalization: Font.AllUppercase; font.letterSpacing: Theme.tLabel * 0.18
                                }
                                MouseArea { id: cancelHit; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: win.cancel() }
                            }
                        }
                    }

                    // ── keys ────────────────────────────────────────────
                    Item {
                        width: parent.width; height: Theme.px(48)
                        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                        Row {
                            x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.s2
                            Key { text: "↵"; anchors.verticalCenter: parent.verticalCenter }
                            Label { text: "Authenticate"; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Row {
                            anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                            spacing: Theme.s2
                            Key { text: "ESC"; anchors.verticalCenter: parent.verticalCenter }
                            Label { text: "Cancel"; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }

                // the keyboard: an invisible field holds focus; the line above draws it
                TextInput {
                    id: input
                    width: 0; height: 0; opacity: 0
                    focus: true
                    echoMode: TextInput.Password
                    onTextChanged: if (text !== "") win.wrong = false
                    Keys.onPressed: ev => {
                        if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) win.submit();
                        else if (ev.key === Qt.Key_Escape) win.cancel();
                        else return;
                        ev.accepted = true;
                    }
                }
            }
        }
    }
}
