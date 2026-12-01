pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

// Settings → Account: the picture (~/.face, which login screens and the lock screen show; AccountsService
// gets it too when it runs), the name, and the password. Name and password change in a terminal: both ask
// for the password, and that belongs to passwd and chfn, not to a settings window.
Column {
    id: root
    width: parent ? parent.width : 0
    Component.onCompleted: Probe.need("host")
    readonly property string home: Quickshell.env("HOME")
    property int stamp: 0                  // a new picture: reload

    Row {
        spacing: Theme.px(24)
        bottomPadding: Theme.px(30)
        Rectangle {
            width: Theme.px(96); height: width
            color: Theme.ink5; border.width: 1; border.color: Theme.ink4
            Image {
                id: face
                anchors.fill: parent; anchors.margins: 1
                source: Ui.demo ? "" : "file://" + root.home + "/.face?" + root.stamp
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectCrop
                cache: false
            }
            Icon { anchors.centerIn: parent; visible: face.status !== Image.Ready; name: "user-round"; size: 36; color: Theme.ink3 }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(6)
            Text { text: Probe.host.realname || Probe.host.user || ""; color: Theme.ink; font.family: Theme.fDisplay; font.weight: Font.Light; font.pixelSize: Theme.px(28) }
            Text { text: Probe.host.user ? Probe.host.user + " @ " + (Probe.host.hostname || "") : ""; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(12) }
        }
    }

    // a picture: chosen with the file dialog, cut square and kept small, as ~/.face
    Process {
        id: pick
        onRunningChanged: Ui.picking = running
        command: ["sh", "-c", "f=$(zenity --file-selection --title='Choose a picture' --file-filter='Pictures | *.png *.jpg *.jpeg *.webp *.gif' 2>/dev/null) && [ -n \"$f\" ] && echo \"$f\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim();
                if (!f) return;
                // magick when present (square, 256 px), else the file as it is
                Run.sys(["sh", "-c", "if command -v magick >/dev/null; then magick \"$1\" -auto-orient -thumbnail 256x256^ -gravity center -extent 256x256 \"$HOME/.face.new\"; "
                         + "else cp \"$1\" \"$HOME/.face.new\"; fi && mv -f \"$HOME/.face.new\" \"$HOME/.face\" && "
                         + "{ busctl --system call org.freedesktop.Accounts /org/freedesktop/Accounts/User$(id -u) org.freedesktop.Accounts.User SetIconFile s \"$HOME/.face\" 2>/dev/null; true; }", "sh", f],
                        "Picture", () => root.stamp++);
            }
        }
    }

    SetGroup {
        width: root.width
        number: 1
        group: ({ title: "You", rows: [
            { t: "button", title: "Picture", sub: "Shown on the lock screen and the login screen", btns: () => [
                ["Remove", R => R.sys(["rm", "-f", root.home + "/.face"], "Picture", () => root.stamp++)],
                ["Choose", () => pick.running = true] ] },
            { t: "button", title: "Full name", sub: "How you are greeted; asks for your password", btns: () => [
                ["Change", R => R.inTerminal(["sh", "-c", "chfn -f \"$(printf 'Full name: ' >&2; read n; echo \"$n\")\"; printf '\\nPress Enter to close. '; read _"])] ] },
            { t: "button", title: "Password", sub: "The one for the lock screen, sudo and logging in", btns: () => [
                ["Change", R => R.inTerminal(["sh", "-c", "passwd; printf '\\nPress Enter to close. '; read _"])] ] },
        ] })
    }
}
