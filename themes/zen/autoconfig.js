
// Yohaku (themes/zen in the Yohaku repo): the shell's look for Zen, only in the Yohaku session. That session's
// XDG_CONFIG_HOME has a "zen" folder beside it with the theme; on any other desktop there is none and
// nothing happens here.
try {
  const yohakuHome = Services.env.get("XDG_CONFIG_HOME");
  if (yohakuHome && !Services.appinfo.inSafeMode) {
    const yohakuDir = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
    yohakuDir.initWithPath(yohakuHome);
    const yohakuModule = yohakuDir.parent.clone();
    yohakuModule.append("zen");
    yohakuModule.append("yohaku.sys.mjs");
    if (yohakuModule.exists()) {
      Services.io.getProtocolHandler("resource").QueryInterface(Ci.nsIResProtocolHandler)
        .setSubstitution("yohaku", Services.io.newFileURI(yohakuModule.parent));
      ChromeUtils.importESModule("resource://yohaku/yohaku.sys.mjs");
    }
  }
} catch (e) {
  Cu.reportError(e);
}
