#!/bin/sh
# Default apps by file type (2026-12-07): browser and mail links, images, PDF, video and
# audio, and a text editor for code, scripts and config files. A type the
# user already set in mimeapps.list is left alone, and an app that is not
# installed is skipped. Folders have their own migration.
set -eu
command -v xdg-mime >/dev/null 2>&1 || exit 0
command -v python3 >/dev/null 2>&1 || exit 0

python3 -I - <<'PY'
import os, subprocess

home = os.path.expanduser("~")
config = os.environ.get("XDG_CONFIG_HOME") or os.path.join(home, ".config")
data = [os.environ.get("XDG_DATA_HOME") or os.path.join(home, ".local/share")]
data += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")

def find(relative):
    for base in data:
        path = os.path.join(base, relative)
        if os.path.isfile(path):
            return path

def lines(path):
    if not path or not os.path.isfile(path):
        return []
    with open(path, encoding="utf-8", errors="replace") as f:
        return [line.strip() for line in f]

def chosen():
    keys, inside = set(), False
    for line in lines(os.path.join(config, "mimeapps.list")):
        if line.startswith("["):
            inside = line == "[Default Applications]"
        elif inside and "=" in line:
            keys.add(line.split("=", 1)[0].strip())
    return keys

def declared(desktop):
    for line in lines(find("applications/" + desktop)):
        if line.startswith("MimeType="):
            return [t for t in line.split("=", 1)[1].split(";") if t]
    return []

# Every text type of the shared MIME database: text/* and the application/*
# types that are subclasses of text/plain (JSON, shell scripts and so on).
def text_types():
    parents = {}
    for line in lines(find("mime/subclasses")):
        child, parent = line.split()
        parents.setdefault(child, set()).add(parent)

    def textual(mime, seen=()):
        return mime == "text/plain" or any(
            textual(p, seen + (mime,)) for p in parents.get(mime, ()) if p not in seen)

    # Not for a plain editor: pages, calendars, contacts, tables, documents.
    skip = {"text/html", "application/xhtml+xml", "text/calendar", "text/vcard",
            "text/directory", "text/csv", "text/tab-separated-values", "text/rtf",
            "application/rtf", "text/uri-list", "application/x-desktop"}
    known = set(lines(find("mime/types"))) | set(parents)
    return sorted(
        m for m in known
        if m not in skip and m.split("/")[0] in ("text", "application")
        and (m.startswith("text/") or textual(m)))

wanted = [
    ("brave-origin.desktop",
     ["text/html", "x-scheme-handler/http", "x-scheme-handler/https",
      "x-scheme-handler/mailto"]),
    ("org.gnome.Loupe.desktop", declared("org.gnome.Loupe.desktop")),
    ("org.gnome.Papers.desktop", declared("org.gnome.Papers.desktop")),
    ("mpv.desktop",
     [t for t in declared("mpv.desktop") if t.startswith(("video/", "audio/"))]),
    ("org.xfce.mousepad.desktop", text_types()),
]

taken = chosen()
for desktop, types in wanted:
    if not find("applications/" + desktop):
        continue
    new = [t for t in types if t not in taken]
    if new:
        subprocess.run(["xdg-mime", "default", desktop, *new], check=True)
        taken.update(new)
PY
