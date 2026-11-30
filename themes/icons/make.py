#!/usr/bin/env python3
"""Build the Yohaku icon theme (themes/icons/Yohaku) from Lucide (ISC), the line icons Strata draws too.

  make.py [LUCIDE_DIR]     LUCIDE_DIR = an unpacked lucide-static package; without it, `npm pack
                           lucide-static@VERSION` fetches one into a temporary folder

Only what a file manager shows is replaced: folders, files by kind, drives, the trash. Everything else
(applications, symbolic icons) comes from the themes in INHERITS. Icons are bone line drawings on nothing;
the stroke is thinner in the bigger sizes, so a 128 px folder is drawn with about the same 2-3 px line as
a 32 px one, the way the shell draws its hairlines.

GTK looks a list of names up theme by theme (all names in this theme first), so a kind's generic name
here (image-x-generic) also wins over a specific one further down (image-jpeg in Papirus).
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

VERSION = "1.84.0"
INK = "#cdc4ba"
HERE = Path(__file__).resolve().parent
OUT = HERE / "Yohaku"
INHERITS = "Adwaita,Papirus-Dark,hicolor"

# (directory, nominal size, min, max, stroke width in the 24-unit Lucide grid)
SIZES = [("16", 16, 8, 23, 1.75), ("32", 32, 24, 47, 1.25), ("64", 64, 48, 95, 0.9),
         ("128", 128, 96, 191, 0.55), ("256", 256, 192, 512, 0.32)]

FOLDER = "folder"
ICONS = {
    "places": {
        **{n: FOLDER for n in ("folder", "folder-documents", "folder-music", "folder-pictures", "folder-videos",
                               "folder-templates", "folder-publicshare", "folder-saved-search", "folder-remote",
                               "user-desktop", "folder-recent")},
        "folder-download": "folder-down",
        **{n: "folder-open" for n in ("folder-open", "folder-drag-accept", "folder-visiting")},
        "user-home": "house",
        "user-trash": "trash", "user-trash-full": "trash-2",
        "network-workgroup": "network", "network-server": "network",
    },
    "devices": {
        **{n: "hard-drive" for n in ("drive-harddisk", "drive-harddisk-system", "drive-harddisk-solidstate",
                                     "drive-multidisk")},
        **{n: "usb" for n in ("drive-removable-media", "drive-removable-media-usb", "media-removable",
                              "media-flash")},
        **{n: "disc-3" for n in ("drive-optical", "media-optical")},
        "phone": "smartphone",
    },
    "mimetypes": {
        "inode-directory": FOLDER,
        **{n: "file-text" for n in ("text-x-generic", "text-plain", "x-office-document", "application-pdf")},
        **{n: "file-terminal" for n in ("text-x-script", "application-x-shellscript")},
        **{n: "file-code" for n in ("text-html", "text-x-csrc", "text-x-python", "application-json")},
        "image-x-generic": "file-image",
        "audio-x-generic": "file-music",
        "video-x-generic": "file-play",
        **{n: "file-archive" for n in ("package-x-generic", "application-x-archive", "application-zip",
                                       "application-x-compressed-tar")},
        "x-office-spreadsheet": "file-spreadsheet",
        "x-office-presentation": "presentation",
        "font-x-generic": "file-type",
        **{n: "file-cog" for n in ("application-x-executable", "application-x-sharedlib")},
        **{n: "file" for n in ("application-x-generic", "application-octet-stream", "unknown",
                               "text-x-generic-template")},
    },
}
FILLED = {FOLDER, "folder-down", "folder-open"}   # folders get a faint body, as in Strata


def svg(src: Path, stroke: float, filled: bool) -> str:
    s = src.read_text()
    s = s[s.index("<svg"):]                       # drop the licence comment (kept in LICENSE-lucide)
    s = s.replace('stroke="currentColor"', f'stroke="{INK}"')
    s = s.replace('stroke-width="2"', f'stroke-width="{stroke:g}"')
    s = s.replace('class="lucide ', 'class="')
    if filled:
        s = s.replace('fill="none"', f'fill="{INK}" fill-opacity="0.07"', 1)
    return s


def main():
    tmp = None
    if len(sys.argv) > 1:
        lucide = Path(sys.argv[1])
    else:
        tmp = Path(tempfile.mkdtemp())
        subprocess.run(["npm", "pack", f"lucide-static@{VERSION}", "--silent"], cwd=tmp, check=True,
                       stdout=subprocess.DEVNULL)
        subprocess.run(["tar", "xzf", next(tmp.glob("*.tgz")).name], cwd=tmp, check=True)
        lucide = tmp / "package"
    icons = lucide / "icons"
    if OUT.exists():
        shutil.rmtree(OUT)
    dirs = []
    for d, _size, _lo, _hi, stroke in SIZES:
        for ctx, names in ICONS.items():
            out = OUT / d / ctx
            out.mkdir(parents=True)
            dirs.append(f"{d}/{ctx}")
            for name, src in names.items():
                (out / f"{name}.svg").write_text(svg(icons / f"{src}.svg", stroke, src in FILLED))
    ctxname = {"places": "Places", "devices": "Devices", "mimetypes": "MimeTypes"}
    lines = ["[Icon Theme]", "Name=Yohaku", "Comment=Bone line icons for files and places (Lucide, ISC)",
             f"Inherits={INHERITS}", "Directories=" + ",".join(dirs), ""]
    for d, size, lo, hi, _ in SIZES:
        for ctx in ICONS:
            lines += [f"[{d}/{ctx}]", f"Size={size}", f"MinSize={lo}", f"MaxSize={hi}",
                      f"Context={ctxname[ctx]}", "Type=Scalable", ""]
    (OUT / "index.theme").write_text("\n".join(lines))
    shutil.copy(lucide / "LICENSE", OUT / "LICENSE-lucide")
    if tmp:
        shutil.rmtree(tmp)
    n = sum(len(v) for v in ICONS.values())
    print(f"{OUT}: {n} names × {len(SIZES)} sizes")


if __name__ == "__main__":
    main()
