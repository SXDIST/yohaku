#!/usr/bin/env python3
"""A silent MPRIS player for the test stand: metadata and a running position, no audio. Run it on the
stand's private bus (dev/nested.sh player …) so the shell's player, lyrics and covers can be checked
without touching a real player.

  fake-player.py ARTIST TITLE ALBUM LENGTH_SECONDS [ART_FILE] [START_SECONDS]

FAKE_LYRICS=file.lrc puts the words in the metadata (xesam:asText), as some players do, so the shell shows
them without looking them up (dev/demo/ has a public-domain song for recordings).
"""
import sys, time, os
from gi.repository import Gio, GLib

artist, title, album, length = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
art = sys.argv[5] if len(sys.argv) > 5 and sys.argv[5] else ""
start_at = float(sys.argv[6]) if len(sys.argv) > 6 else 0.0
lyrics = open(os.environ["FAKE_LYRICS"]).read() if os.environ.get("FAKE_LYRICS") else ""

XML = """<node>
 <interface name="org.mpris.MediaPlayer2">
  <method name="Raise"/><method name="Quit"/>
  <property name="Identity" type="s" access="read"/><property name="CanRaise" type="b" access="read"/>
  <property name="CanQuit" type="b" access="read"/><property name="HasTrackList" type="b" access="read"/>
  <property name="DesktopEntry" type="s" access="read"/>
  <property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/>
 </interface>
 <interface name="org.mpris.MediaPlayer2.Player">
  <method name="PlayPause"/><method name="Play"/><method name="Pause"/><method name="Stop"/>
  <method name="Next"/><method name="Previous"/>
  <method name="Seek"><arg name="Offset" type="x" direction="in"/></method>
  <method name="SetPosition"><arg name="TrackId" type="o" direction="in"/><arg name="Position" type="x" direction="in"/></method>
  <signal name="Seeked"><arg name="Position" type="x"/></signal>
  <property name="PlaybackStatus" type="s" access="read"/><property name="Metadata" type="a{sv}" access="read"/>
  <property name="Position" type="x" access="read"/><property name="Rate" type="d" access="readwrite"/>
  <property name="Volume" type="d" access="readwrite"/>
  <property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/>
  <property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
  <property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
  <property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
 </interface>
</node>"""

state = {"playing": True, "base": start_at, "t0": time.monotonic()}
def pos():
    p = state["base"] + (time.monotonic() - state["t0"] if state["playing"] else 0)
    return min(p, length)

def meta():
    m = {"mpris:trackid": GLib.Variant("o", "/yohaku/track/1"), "mpris:length": GLib.Variant("x", int(length * 1e6)),
         "xesam:title": GLib.Variant("s", title), "xesam:artist": GLib.Variant("as", [artist]),
         "xesam:album": GLib.Variant("s", album)}
    if lyrics: m["xesam:asText"] = GLib.Variant("s", lyrics)
    if art: m["mpris:artUrl"] = GLib.Variant("s", "file://" + os.path.abspath(art))
    return GLib.Variant("a{sv}", m)

def prop(iface, name):
    if iface == "org.mpris.MediaPlayer2":
        return {"Identity": GLib.Variant("s", os.environ.get("FAKE_PLAYER_NAME", "Test player")), "CanRaise": GLib.Variant("b", False), "CanQuit": GLib.Variant("b", False),
                "HasTrackList": GLib.Variant("b", False), "DesktopEntry": GLib.Variant("s", ""),
                "SupportedUriSchemes": GLib.Variant("as", []), "SupportedMimeTypes": GLib.Variant("as", [])}[name]
    return {"PlaybackStatus": GLib.Variant("s", "Playing" if state["playing"] else "Paused"), "Metadata": meta(),
            "Position": GLib.Variant("x", int(pos() * 1e6)), "Rate": GLib.Variant("d", 1.0), "Volume": GLib.Variant("d", 1.0),
            "MinimumRate": GLib.Variant("d", 1.0), "MaximumRate": GLib.Variant("d", 1.0),
            **{k: GLib.Variant("b", True) for k in ("CanGoNext", "CanGoPrevious", "CanPlay", "CanPause", "CanSeek", "CanControl")}}[name]

conn = None
def changed(names):
    conn.emit_signal(None, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged",
                     GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", {n: prop("org.mpris.MediaPlayer2.Player", n) for n in names}, [])))

def call(c, sender, path, iface, method, params, inv):
    if method in ("PlayPause", "Play", "Pause"):
        p = pos(); state["playing"] = {"PlayPause": not state["playing"], "Play": True, "Pause": False}[method]
        state["base"], state["t0"] = p, time.monotonic(); changed(["PlaybackStatus"])
    elif method in ("SetPosition", "Seek"):
        p = params.unpack()[1] / 1e6 if method == "SetPosition" else pos() + params.unpack()[0] / 1e6
        state["base"], state["t0"] = max(0, min(length, p)), time.monotonic()
        c.emit_signal(None, path, "org.mpris.MediaPlayer2.Player", "Seeked", GLib.Variant("(x)", (int(state["base"] * 1e6),)))
    inv.return_value(None)

def get(c, sender, path, iface, name): return prop(iface, name)

def on_bus(c, name):
    global conn; conn = c
    info = Gio.DBusNodeInfo.new_for_xml(XML)
    for i in info.interfaces: c.register_object("/org/mpris/MediaPlayer2", i, call, get, None)

Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2.yohakutest", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
GLib.MainLoop().run()
