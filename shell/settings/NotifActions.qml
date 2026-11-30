import QtQuick
import Quickshell
import qs
import qs.services

// Settings → Notifications: send one to see the cards as they are set, and empty the list.
ActionRow {
    title: "Try it"
    sub: Notifs.history.length ? Notifs.history.length + " in the control centre's list" : "The list is empty"
    TextButton {
        text: "Send a test"
        // only to our own daemon: on the dev stand without its private bus the card would land in the
        // session you are working in
        onClicked: Notifs.enabled
            ? Quickshell.execDetached(["notify-send", "-a", "Yohaku", "-i", "preferences-system", "A test",
                                       "This is how cards look now. It goes in " + (Prefs.notifTimeout > 0 ? Prefs.notifTimeout + " s." : "when you close it.")])
            : console.log("dev, not done: test notification (reload --private-bus for one)")
    }
    TextButton { text: "Clear the list"; quiet: true; enabled: Notifs.history.length > 0; onClicked: Notifs.clear() }
}
