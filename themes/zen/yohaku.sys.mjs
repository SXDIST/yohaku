/* Yohaku for Zen: the shell's look, only in the Yohaku session.
 *
 * Zen's autoconfig (autoconfig.js, appended to the install's config.js) imports this module when the session's
 * theme folder exists: a "zen" folder beside the session's XDG_CONFIG_HOME, which session/sync-config-home
 * fills (chrome.css and content.css from make-theme, with the fonts chosen in Settings, and a link to this
 * file). On any other desktop that folder does not exist and Zen starts as it always does.
 *
 * What it does:
 *  - puts chrome.css into every chrome document (the browser window, its popups and dialogs) and registers
 *    content.css for the about: pages it names, both as user sheets. Nothing is written into the profile;
 *  - lets menus, panels and tooltips play their way out (below);
 *  - gives a few of Zen's own settings Yohaku's values on the default branch (never saved, so another desktop
 *    sees Zen's defaults, and anything you set yourself in Zen still wins);
 *  - checks the two files again when a Zen window is activated: after Settings → Fonts, or an edit of the
 *    theme, the next click into Zen swaps them in place. One stat per file; nothing polls.
 */

const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);

// the folder this module was loaded from (resource://yohaku/, set up by autoconfig.js)
const DIR = Services.io
  .getProtocolHandler("resource")
  .QueryInterface(Ci.nsIResProtocolHandler)
  .getSubstitution("yohaku")
  .QueryInterface(Ci.nsIFileURL).file;

// Zen's own settings, as Yohaku draws them: no gaps or rounding (the parts are told apart by hairlines),
// always dark, no colour taken from the system's accent or from favicons
const DEFAULTS = {
  "zen.theme.content-element-separation": 0,
  "zen.theme.border-radius": 0,
  "zen.view.window.scheme": 0,
  "zen.theme.use-system-colors": false,
  "zen.theme.essentials-favicon-bg": false,
  "zen.view.grey-out-inactive-windows": false,
  "zen.theme.acrylic-sidebar": false,
  "zen.theme.acrylic-urlbar": false,
  "zen.widget.linux.transparency": false,
  "browser.display.background_color.dark": "#000000",
  "browser.tabs.tabMinWidth": 50,
  // menus and panels may play their way out: without it Firefox on Linux takes a closing popup away at once
  "ui.panelAnimations": 1,
};

function setDefaults() {
  const b = Services.prefs.getDefaultBranch("");
  for (const [k, v] of Object.entries(DEFAULTS)) {
    try {
      if (typeof v === "boolean") b.setBoolPref(k, v);
      else if (typeof v === "number") b.setIntPref(k, v);
      else b.setStringPref(k, v);
    } catch (e) {
      // a pref of another type in a newer Zen: leave Zen's
    }
  }
}

// chrome.css goes into each chrome document (the browser window and its popups, dialogs, the library) as a
// user sheet, so web pages never even parse it; user sheets because only a user !important beats Zen's own
// !important rules. content.css is a user sheet for all documents: it names its about: pages with
// @-moz-document. (A ::part() rule from a user sheet does not apply; chrome.css styles popups' insides
// through toolkit variables instead.)
const docs = new Set(); // WeakRefs to the chrome windows that carry chrome.css
const files = { chrome: { stamp: 0, spec: null }, content: { stamp: 0, spec: null } };

function fileSpec(name) {
  const f = DIR.clone();
  f.append(name + ".css");
  let stamp = 0;
  try {
    if (f.exists()) stamp = f.lastModifiedTime;
  } catch (e) {}
  return { stamp, spec: stamp ? Services.io.newFileURI(f).spec + "?" + stamp : null };
}

function dress(win, oldSpec) {
  const spec = files.chrome.spec;
  try {
    if (spec) win.windowUtils.loadSheetUsingURIString(spec, win.windowUtils.USER_SHEET);
    if (oldSpec && oldSpec !== spec) win.windowUtils.removeSheetUsingURIString(oldSpec, win.windowUtils.USER_SHEET);
  } catch (e) {
    console.error("[yohaku] chrome.css", e);
  }
}

function sync() {
  const chrome = fileSpec("chrome");
  if (chrome.stamp !== files.chrome.stamp) {
    const old = files.chrome.spec;
    files.chrome = chrome;
    for (const ref of docs) {
      const win = ref.deref();
      if (!win || win.closed) docs.delete(ref);
      else dress(win, old);
    }
  }
  const content = fileSpec("content");
  if (content.stamp !== files.content.stamp) {
    const old = files.content.spec;
    // pages in content processes load registered sheets themselves, and their sandbox may not read the
    // session's folder: the sheet goes to them as text in a data: URI
    if (content.spec) {
      try {
        const f = DIR.clone();
        f.append("content.css");
        content.spec = "data:text/css;charset=utf-8," + encodeURIComponent(Cu.readUTF8File(f));
      } catch (e) {
        content.spec = null;
        console.error("[yohaku] content.css", e);
      }
    }
    files.content = content;
    if (content.spec === old) return; // touched, not changed
    // the new one first, then the old one away: no frame without the theme
    if (content.spec) {
      try {
        sss.loadAndRegisterSheet(Services.io.newURI(content.spec), sss.USER_SHEET);
      } catch (e) {
        console.error("[yohaku] content.css", e);
      }
    }
    if (old) {
      const uri = Services.io.newURI(old);
      if (sss.sheetRegistered(uri, sss.USER_SHEET)) sss.unregisterSheet(uri, sss.USER_SHEET);
    }
  }
}

// Popups leaving. Firefox keeps a closing popup on screen until its transition ends, but only when the popup
// carries an "animate" attribute; toolkit's panel.js sets it for arrow panels alone. Plain menus (context
// menus, menu lists, the sidebar's menus) and tooltips get it here: "open" while showing, "close" while
// hiding, gone when hidden. Arrow panels get "close" too, after panel.js has set its "cancel" (a listener in
// the bubbling phase runs after the panel's own): Firefox waits on "cancel" only when the popup is dismissed,
// not when an item is chosen or the panel is closed by code. chrome.css hangs the way in and out on it.
function plainPopup(e) {
  const p = e.target;
  return (p.localName === "menupopup" || p.localName === "tooltip") && p.getAttribute("type") !== "arrow" && p.getAttribute("animate") !== "false" ? p : null;
}
const popupMotion = {
  popupshowing: e => plainPopup(e)?.setAttribute("animate", "open"),
  popuphiding: e => plainPopup(e)?.setAttribute("animate", "close"),
  popuphidden: e => plainPopup(e)?.removeAttribute("animate"),
};
function arrowLeaving(e) {
  const p = e.target;
  if (p.localName === "panel" && p.getAttribute("type") === "arrow" && p.hasAttribute("animate") && p.getAttribute("animate") !== "false") {
    p.setAttribute("animate", "close");
  }
}

setDefaults();
sync();

Services.obs.addObserver(win => {
  // every chrome document: the browser window, its dialogs, the library, the about: pages' sub-dialogs
  if (!win.location || win.location.protocol !== "chrome:") return;
  docs.add(new WeakRef(win));
  dress(win, null);
  for (const [type, fn] of Object.entries(popupMotion)) win.addEventListener(type, fn, true);
  win.addEventListener("popuphiding", arrowLeaving);
  win.addEventListener(
    "load",
    () => {
      if (win.document.documentElement.getAttribute("windowtype") === "navigator:browser") {
        win.document.documentElement.setAttribute("yohaku", "");
        win.addEventListener("activate", sync);
      }
    },
    { once: true }
  );
}, "chrome-document-global-created");
