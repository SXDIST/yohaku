# Yohaku mockup

Static HTML mockup of the look, at the real size of DP-1 (2560×1440, scale 1).
Nothing here touches the running session: pages are rendered by headless Chromium.

- `tokens.css`: colours, type, spacing, shape and motion. Becomes `shell/Theme.qml` one to one.
- `base.css`: shared primitives (label, spec row, panel with grain and corner ticks, keycap).
- `type.html`: font study. Ryoku's fonts (Fraunces, Space Grotesk, Space Mono) have no Cyrillic.
- `desktop.html`, `launcher.html`, `lock.html`, `control.html`: screens. `scene.js` draws the bar and two niri columns.
- `states.html`: the bar in calm / default / attention states.
- `control-detail.html`: control centre overview and its Bluetooth and Sound pages (`cc.js`, `control.css`).
- `media-bar.html`: music in the bar, user options (text, visualizer, edge) and the right-click menu.
- `media.html`, `media-eq.html`: player with synced lyrics / equalizer; spectrum and EQ share one log frequency axis (`media.js`, `media.css`).
- `art.js`: the cover as ASCII from chafa (`--symbols ascii -c none --font-ratio 1/2`), 64×32 / 30×15 / 22×11.
- `motion.html`: live motion study (open/close, ASCII decode on track change, workspace slide, notification
  timer, lyrics glide + fill, spectrum with peak hold). Open it in a browser; `shots/motion.mp4` is a recording.
- `edge-states.html`: empty and error states (nothing playing, unsynced / instrumental / missing lyrics,
  Do not disturb, offline, no launcher results, Easy Effects off, failed action, loading).
- `settings.html`: Settings app, Bar page with live preview (`screens.css`, `screens.js`).
- `switcher.html`: Alt+Tab by recency with ASCII window previews; Super opens niri's own overview.
- `clipboard.html`: launcher Clipboard tab: pinned, history, ASCII image preview.
- `capture.html`, `capture-done.html`: region capture with guides and mode toolbar; post-capture toast.
- `osd.html`: small OSDs: layout, mic mute, Caps Lock, output change, Do not disturb.
- `screens-art.js`, `screens-icons.js`: ASCII previews (chafa) and extra Lucide icons for those pages.
- `walls.html`: wallpaper contact sheet made with `../scripts/yohaku-wall` (any image → dots or ASCII in bone,
  auto-invert, right/left/fill/fit placement, `--lock`); samples and credits in `assets/walls/`.
- `icons.js`: Lucide icons (ISC) generated from `assets/icons/*.svg`.
- `assets/wall-moon.png`: halftone wallpaper made with ImageMagick from
  "FullMoon2010.jpg" by Gregory H. Revera, CC BY-SA 3.0, Wikimedia Commons.
- `assets/art.png`: placeholder cover, dithered from Hokusai's "The Great Wave" (public domain).

Contrast: text tokens are ≥ 4.4:1 on the panel surface (`ink-3`), `ink-4` is for hairlines only.

```sh
./fetch-fonts.sh      # once: fonts into ./fonts (not committed)
./render.sh           # all pages → shots/*.png (size from <meta name="shot">, default 2560×1440)
./render.sh launcher  # one page
```

## Outside the mockup

- `../themes/`: apps in the Yohaku look (kitty, GTK 3/4 incl. libadwaita, Qt via qt6ct, Spotify via Spicetify),
  active only in the Yohaku session. Previews in `../themes/previews/`, made headless by `../themes/test/capture.sh`.
- `../session/`: how the Yohaku session starts and stays apart from another desktop (own user unit, own config home).
- `../scripts/yohaku-wall`: wallpaper pipeline.
