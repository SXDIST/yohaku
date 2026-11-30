#!/usr/bin/env python3
"""A GTK 3 window with the usual widgets, for theme previews. NON_UNIQUE."""
import sys, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gio

def build(app):
    win = Gtk.ApplicationWindow(application=app, title="Yohaku · GTK 3", default_width=1400, default_height=900)
    hb = Gtk.HeaderBar(title="Yohaku · GTK 3", subtitle="adw-gtk3-dark + gtk.css", show_close_button=True); win.set_titlebar(hb)
    hb.pack_start(Gtk.Button.new_from_icon_name("go-previous-symbolic", Gtk.IconSize.BUTTON))
    grid = Gtk.Grid(column_spacing=16, row_spacing=16, margin=32)
    grid.attach(Gtk.Label(label="Буфер обмена — Clipboard", xalign=0), 0, 0, 3, 1)
    b1 = Gtk.Button(label="Apply"); b1.get_style_context().add_class("suggested-action"); grid.attach(b1, 0, 1, 1, 1)
    grid.attach(Gtk.Button(label="Cancel"), 1, 1, 1, 1)
    b3 = Gtk.Button(label="Delete"); b3.get_style_context().add_class("destructive-action"); grid.attach(b3, 2, 1, 1, 1)
    e = Gtk.Entry(text="Анна Соколова"); grid.attach(e, 0, 2, 2, 1)
    sw = Gtk.Switch(active=True, halign=Gtk.Align.START, valign=Gtk.Align.CENTER); grid.attach(sw, 2, 2, 1, 1)
    sw2 = Gtk.Switch(active=False, halign=Gtk.Align.START, valign=Gtk.Align.CENTER); grid.attach(sw2, 3, 2, 1, 1)
    grid.attach(Gtk.CheckButton(label="Check", active=True), 0, 3, 1, 1)
    r1 = Gtk.RadioButton(label="Radio A"); r2 = Gtk.RadioButton.new_with_label_from_widget(r1, "Radio B")
    grid.attach(r1, 1, 3, 1, 1); grid.attach(r2, 2, 3, 1, 1)
    sc = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1); sc.set_value(64); sc.set_hexpand(True); grid.attach(sc, 0, 4, 4, 1)
    pb = Gtk.ProgressBar(fraction=0.38); grid.attach(pb, 0, 5, 4, 1)
    store = Gtk.ListStore(str, str)
    for r in [("Telegram", "2m"), ("Steam", "1h"), ("Yohaku", "3h")]: store.append(r)
    tv = Gtk.TreeView(model=store)
    for i, t in enumerate(["Source", "When"]): tv.append_column(Gtk.TreeViewColumn(t, Gtk.CellRendererText(), text=i))
    tv.get_selection().select_path(Gtk.TreePath(1)); grid.attach(tv, 0, 6, 4, 1)
    combo = Gtk.ComboBoxText(); [combo.append_text(x) for x in ["Speakers", "Headphones"]]; combo.set_active(0); grid.attach(combo, 0, 7, 1, 1)
    win.add(grid); win.show_all()

app = Gtk.Application(application_id="dev.yohaku.ThemePreview3", flags=Gio.ApplicationFlags.NON_UNIQUE)
app.connect("activate", build); app.run(sys.argv[:1])
