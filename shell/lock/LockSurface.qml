pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import qs.wallpaper

// The lock screen of one output: the wallpaper dimmed from the left, a large serif clock, the date,
// what is playing, and one password line. Type anywhere; Enter checks, Esc clears.
WlSessionLockSurface {
    id: surface
    required property var session
    color: Theme.bg

    // Settings → Lock screen → Name and picture: ~/.face and the account's full name
    property string realName: ""
    Process {
        running: Prefs.data.lockUser
        command: ["sh", "-c", "getent passwd \"$(id -un)\" | cut -d: -f5 | cut -d, -f1"]
        stdout: StdioCollector { onStreamFinished: surface.realName = text.trim() }
    }
    readonly property string userName: Ui.demo ? "Mira Sato" : realName || Quickshell.env("USER") || ""
    // how dark the picture gets behind the clock (Settings: 0…1, 0.45 is the drawn default)
    readonly property real dim: Math.min(2, Math.max(0, Prefs.data.lockDim / 0.45))

    readonly property var player: {
        const all = Mpris.players.values;
        for (let i = 0; i < all.length; i++) if (all[i].isPlaying) return all[i];
        return null;
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: opacity = Qt.binding(() => surface.session.leaving ? 0 : 1)
        Behavior on opacity { NumberAnimation { duration: surface.session.leaving ? Theme.mBase : Theme.mSlow; easing.type: Easing.OutCubic } }

        // the live eye stays awake behind the clock: it watches the pointer here too
        Loader {
            anchors.fill: parent
            active: Prefs.wallEye
            sourceComponent: Eye {
                id: lockEye
                alive: true
                dpr: lockEye.Window.window ? lockEye.Window.window.devicePixelRatio : 1
                hasTarget: lockLook.hovered
                target: lockLook.point.position
                HoverHandler { id: lockLook }
            }
        }
        Image {
            anchors.fill: parent
            visible: !Prefs.wallEye
            source: Prefs.wallEye ? "" : Prefs.wallUrl
            fillMode: Image.PreserveAspectCrop
            smooth: Prefs.wallPhoto
            sourceSize: Prefs.wallPhoto ? Qt.size(width, height) : undefined
            asynchronous: true
            cache: false
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, Math.min(0.96, 0.72 * surface.dim)) }
                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, Math.min(0.92, 0.35 * surface.dim)) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, Math.min(0.9, 0.15 * surface.dim)) }
            }
        }
        Grain {}

        Row {
            x: Theme.px(120); y: Theme.px(72)
            spacing: Theme.s2
            Text { text: "余白"; color: Theme.ink3; font.family: Theme.fCjk; font.pixelSize: Theme.tLabel; anchors.verticalCenter: parent.verticalCenter }
            Label { text: "· Yohaku"; anchors.verticalCenter: parent.verticalCenter }
        }

        Column {
            x: Theme.px(120)
            anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.px(140)
            width: Theme.px(980)

            Text {
                text: Time.hhmm
                color: Theme.ink
                font.family: Theme.fDisplay; font.pixelSize: Theme.px(248); font.weight: Font.ExtraLight
                font.variableAxes: { "wght": 200, "opsz": 72 }      // display cut: thin, high contrast
                font.letterSpacing: -Theme.px(248) * 0.02
                lineHeight: 0.86
            }
            Text {
                visible: Prefs.data.lockDate
                height: visible ? implicitHeight : Theme.px(28)
                topPadding: Theme.px(28); bottomPadding: Theme.px(56)
                text: Qt.locale("en_GB").toString(Time.now, "dddd, d MMMM")
                color: Theme.ink2
                font.family: Theme.fDisplay; font.pixelSize: Theme.px(38); font.weight: Font.Light; font.italic: true
                font.variableAxes: { "wght": 300, "opsz": 36 }
            }
            Row {
                visible: !!surface.player && Prefs.lockTrack
                spacing: Theme.px(14)
                height: visible ? implicitHeight : 0
                Icon { name: "volume-2"; color: Theme.ink3; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.StyledText
                    text: surface.player ? (surface.player.trackArtist ? surface.player.trackArtist + " — " : "") + "<i>" + (surface.player.trackTitle || "") + "</i>" : ""
                    color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(14)
                }
            }

            // what came in: a count, or the newest three (Settings → Lock screen → Notifications)
            Column {
                readonly property var list: Notifs.history
                visible: Prefs.data.lockNotifs !== "off" && list.length > 0
                height: visible ? implicitHeight : 0
                topPadding: Theme.px(18)
                spacing: Theme.px(6)
                Label { text: parent.list.length === 1 ? "1 notification" : parent.list.length + " notifications" }
                Repeater {
                    model: Prefs.data.lockNotifs === "full" ? parent.list.slice(-3).reverse() : []
                    Text {
                        required property var modelData
                        width: Theme.px(520); elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: (modelData.appName ? modelData.appName + " · " : "") + (modelData.summary || "")
                        color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                    }
                }
            }
            // whose session this is
            Row {
                visible: Prefs.data.lockUser && !!surface.userName
                height: visible ? implicitHeight : 0
                topPadding: Theme.px(40)
                spacing: Theme.px(12)
                Image {
                    id: face
                    width: Theme.px(28); height: width
                    source: Ui.demo ? "" : "file://" + Quickshell.env("HOME") + "/.face"
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    cache: false
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: surface.userName
                    color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(14)
                }
            }

            // the password line
            Item {
                width: Theme.px(520); height: Theme.px(56 + 36)
                Item {
                    id: line
                    y: Theme.px(56); width: parent.width; height: Theme.px(36)
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -Theme.px(7)
                        spacing: Theme.px(10)
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "•".repeat(Math.min(surface.session.buffer.length, 32))
                            color: Theme.ink
                            font.family: Theme.fMono; font.pixelSize: Theme.px(18); font.letterSpacing: Theme.px(9)
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1; height: Theme.px(22); color: Theme.ink
                            visible: !surface.session.busy
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                PauseAnimation { duration: 600 }
                                NumberAnimation { to: 0; duration: 1 }
                                PauseAnimation { duration: 500 }
                                NumberAnimation { to: 1; duration: 1 }
                            }
                        }
                    }
                    Text {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -Theme.px(7) }
                        text: Niri.layoutShort
                        color: Theme.ink3
                        font.family: Theme.fMono; font.pixelSize: Theme.px(11.5); font.letterSpacing: Theme.px(11.5) * 0.06
                    }
                    // underline: bone; the signal colour only while a failure is on screen; a running
                    // segment while PAM checks
                    Rectangle {
                        id: under
                        anchors.bottom: parent.bottom
                        width: parent.width; height: 1
                        color: surface.session.failed ? Theme.signal : Theme.ink2
                        Behavior on color { ColorAnimation { duration: Theme.mBase } }
                        clip: true
                        Rectangle {
                            visible: surface.session.busy
                            width: parent.width * 0.22; height: 1; color: Theme.ink
                            NumberAnimation on x { running: surface.session.busy; loops: Animation.Infinite; from: -under.width * 0.22; to: under.width; duration: 900; easing.type: Easing.InOutCubic }
                        }
                    }
                }
            }
            Text {
                topPadding: Theme.px(14)
                height: Theme.px(14 + 16)
                text: surface.session.message || (surface.session.inGrace ? "Press any key." : surface.session.fingerSays)
                color: surface.session.failed ? Theme.ink2 : Theme.ink3
                font.family: Theme.fUi; font.pixelSize: Theme.tSmall
            }
        }

        // keyboard: an invisible field holds focus; the line above only draws its length
        TextInput {
            id: input
            width: 0; height: 0; opacity: 0
            focus: true
            echoMode: TextInput.Password
            onTextChanged: if (text !== surface.session.buffer) { surface.session.buffer = text; surface.session.failed = false; surface.session.message = ""; }
            Keys.onPressed: ev => {
                if (surface.session.inGrace) { surface.session.wake(); ev.accepted = true; return; }
                if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { surface.session.submit(); ev.accepted = true; }
                else if (ev.key === Qt.Key_Escape) { surface.session.buffer = ""; ev.accepted = true; }
            }
        }
        Connections {   // PAM clears the buffer after each attempt
            target: surface.session
            function onBufferChanged() { if (input.text !== surface.session.buffer) input.text = surface.session.buffer; }
        }
        MouseArea { anchors.fill: parent; onClicked: { surface.session.wake(); input.forceActiveFocus(); } }
    }
}
