"""Private, per-user installation journal. Never source saved data as shell code."""
import configparser
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "lagoon"
PENDING = STATE / "pending"
PANELS = CONFIG / "plasma-org.kde.plasma.desktop-appletsrc"
SPICE = CONFIG / "spicetify/config-xpui.ini"
SCHEMA = "org.gnome.desktop.interface"


def read(path):
    return path.read_text() if path.is_file() else None


def write(path, text):
    if text is None:
        path.unlink(missing_ok=True)
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False) as f:
        f.write(text)
    if path.is_file():
        shutil.copymode(path, f.name)
    os.replace(f.name, path)


def query(*args):
    if not shutil.which(args[0]):
        return ""
    proc = subprocess.run(args, capture_output=True, text=True)
    return proc.stdout.strip() if not proc.returncode else ""


def gsettings():
    return {k: query("gsettings", "get", SCHEMA, k)
            for k in ("gtk-theme", "icon-theme", "cursor-theme")}


def spotify_path():
    if not shutil.which("spicetify") or not SPICE.is_file():
        sys.exit("Initialize Spicetify before enabling --spotify.")
    ini = configparser.ConfigParser(interpolation=None, strict=False)
    ini.read(SPICE)
    configured = ini.get("Setting", "spotify_path", fallback="")
    for root in [Path(configured), Path("/opt/spotify"), DATA / "spotify-launcher/install/usr/share/spotify"]:
        if root.is_absolute() and (root / "Apps").is_dir() and (root / "spotify").is_file():
            if not os.access(root / "Apps", os.W_OK):
                sys.exit(f"Spicetify cannot write to {root}/Apps. Use --bowl instead of --suite to skip Spotify.")
            return root
    sys.exit("Spotify installation not found. Check spotify_path or omit --spotify.")


def spice(*args):
    subprocess.run(["spicetify", *args, "-n"], check=True)


def config_files(spotify, firefox):
    for name in (
        "kdeglobals", "kcminputrc", "kwinrc", "ksplashrc", "plasmarc", "konsolerc",
        "kscreenlockerrc", "systemsettingsrc", "plasmashellrc", "kglobalshortcutsrc",
        "Kvantum/kvantum.kvconfig", "klassy/klassyrc", "klassy/windecopresetsrc",
        "gtk-3.0/settings.ini", "gtk-4.0/settings.ini", "gtk-4.0/gtk.css",
        "xsettingsd/xsettingsd.conf", "arch-update/arch-update.conf",
        "onlyoffice/DesktopEditors.conf",
        "plasma-workspace/env/lagoon-gtk3.sh", "plasma-workspace/env/lagoon-qt.sh",
    ):
        yield CONFIG / name
    for name in ("package", "kdeglobals", "kcminputrc", "kwinrc", "ksplashrc", "plasmarc"):
        yield CONFIG / "kdedefaults" / name
    yield PANELS
    yield DATA / "flatpak/overrides/global"
    yield STATE.parent / "arch-update/tray_icon"
    if spotify:
        yield SPICE
    if firefox:
        for root in (CONFIG / "mozilla/firefox", HOME / ".mozilla/firefox"):
            for line in (read(root / "profiles.ini") or "").splitlines():
                if line.startswith("Path="):
                    profile = root / line[5:]
                    if profile.is_dir():
                        for name in ("chrome/lagoon.css", "chrome/userChrome.css", "user.js"):
                            yield profile / name


def save(folder, obj):
    write(folder / "manifest.json", json.dumps(obj, ensure_ascii=False))


def load(folder):
    return json.loads((folder / "manifest.json").read_text())


def signature(path):
    """Detect edited files and new children without following symlinks."""
    digest = hashlib.sha256()
    def visit(p):
        st = p.lstat()
        digest.update(os.fsencode(p.relative_to(path)))
        if p.is_symlink():
            digest.update(os.fsencode(os.readlink(p)))
        elif p.is_dir():
            for child in sorted(p.iterdir()):
                visit(child)
        else:
            digest.update(f"{st.st_size}:{st.st_mtime_ns}".encode())
    if not os.path.lexists(path):
        return None
    visit(path)
    return digest.hexdigest()


def keep_edited(path, name):
    recovered = STATE / "recovered" / str(time.time_ns()) / Path(name).name
    recovered.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    shutil.move(path, recovered)
    print(f"Kept modified asset: {recovered}")


def prepare(work, apply, layout, spotify, firefox, *parts):
    if PENDING.exists():
        sys.exit("Interrupted installation. Run ./uninstall.sh before retrying.")
    work = Path(work)
    assets = {str(DATA / p): str(work / "share" / p) for p in parts}
    if spotify == "true":
        for name in ("user.css", "color.ini"):
            assets[str(CONFIG / "spicetify/Themes/Teal" / name)] = str(work / "Teal" / name)
    for source in assets.values():
        if not Path(source).exists():
            sys.exit(f"Incomplete build: {source}")
    if DATA == HOME / ".local/share" and not os.path.lexists(HOME / ".icons/Teal-cursors"):
        assets[str(HOME / ".icons/Teal-cursors")] = None
    settings = {}
    if apply == "yes":
        for p in config_files(spotify == "true", firefox == "true"):
            if p.is_symlink():
                sys.exit(f"Refusing to replace linked settings: {p}")
            settings[str(p)] = read(p)
    obj = dict(assets=assets, before=settings, layout=layout == "yes",
               gtk=gsettings() if settings else {}, spotify=spotify == "true" and bool(settings),
               theme=query("kreadconfig6", "--file", "kdeglobals", "--group", "KDE",
                           "--key", "LookAndFeelPackage"))
    with tempfile.TemporaryDirectory(dir=STATE) as tmp:
        save(Path(tmp), obj)
        Path(tmp).rename(PENDING)


def remove(p):
    if p.is_symlink() or not p.is_dir():
        p.unlink(missing_ok=True)
    else:
        shutil.rmtree(p)


def deploy():
    obj = load(PENDING)
    for i, (name, source) in enumerate(obj["assets"].items()):
        target = Path(name)
        target.parent.mkdir(parents=True, exist_ok=True)
        backup = PENDING / str(i)
        # Never erase the old target until a complete backup exists.
        if os.path.lexists(target):
            shutil.move(target, backup)
        (PENDING / f"{i}.started").touch()
        if source:
            shutil.move(source, target)
        else:
            target.symlink_to(DATA / "icons/Teal-cursors")


def versions():
    return sorted(STATE.glob("version-*"), reverse=True)


def finish():
    obj = load(PENDING)
    obj["signatures"] = {name: signature(Path(name)) for name in obj["assets"]}
    obj["after"] = {p: read(Path(p)) for p in obj["before"]}
    obj["gtk_after"] = gsettings() if obj["gtk"] else {}
    obj["before"] = {k: v for k, v in obj["before"].items()
                     if v != obj["after"][k] or (obj["layout"] and Path(k) == PANELS)}
    obj["signatures"] = {name: signature(Path(name)) for name in obj["assets"]}
    obj["after"] = {p: obj["after"][p] for p in obj["before"]}
    save(PENDING, obj)
    previous = {}
    for version in reversed(versions()):
        previous.update(load(version)["signatures"])
    folder = STATE / f"version-{time.time_ns()}"
    PENDING.rename(folder)
    # The first version owns the original backup. Later updates only need their
    # intermediate copy until activation succeeds.
    for i, name in enumerate(obj["assets"]):
        backup = folder / str(i)
        if name in previous and os.path.lexists(backup):
            if previous[name] != signature(backup):
                keep_edited(backup, name)
            else:
                remove(backup)


def fields(text):
    section = ""
    for line in (text or "").splitlines(keepends=True):
        if line.startswith("["):
            section = line.strip()
        elif "=" in line and not line.lstrip().startswith(("#", ";")):
            yield (section, line.split("=", 1)[0].strip()), line


def merge(before, after, current):
    """Undo only keys still carrying the installed value. Keep subsequent edits."""
    old, new = dict(fields(before)), dict(fields(after))
    undo = {key: old.get(key, "") for key in old.keys() | new.keys() if old.get(key) != new.get(key)}
    result = []
    section = ""
    for line in current.splitlines(keepends=True):
        if line.startswith("["):
            section = line.strip()
        key = (section, line.split("=", 1)[0].strip())
        if key in undo and line == new.get(key):
            line = undo[key]
        elif "/themes/Lagoon/gtk-4.0/lagoon.css" in line or '// Lagoon' in line or '@import url("lagoon.css")' in line:
            if line not in (before or "") and line in (after or ""):
                continue
        result.append(line)
    return "".join(result)


def undo(folder, rollback=False):
    obj = load(folder)
    settings = obj["before"]
    current = {p: read(Path(p)) for p in settings}
    active = query("kreadconfig6", "--file", "kdeglobals", "--group", "KDE", "--key", "LookAndFeelPackage")
    previous = obj["theme"]
    restore_theme = active == "Lagoon" and previous != "Lagoon" and (not rollback or bool(settings))
    if restore_theme and shutil.which("plasma-apply-lookandfeel") and os.environ.get("DISPLAY", "") + os.environ.get("WAYLAND_DISPLAY", ""):
        subprocess.run(["plasma-apply-lookandfeel", "-a", previous or "org.kde.breezedark.desktop"], cwd="/", check=False)
    for i, name in reversed(list(enumerate(obj["assets"]))):
        marker = folder / f"{i}.started"
        target = Path(name)
        if not marker.exists():
            if rollback and not os.path.lexists(target) and os.path.lexists(folder / str(i)):
                shutil.move(folder / str(i), target)
            continue
        if not rollback and os.path.lexists(target) and signature(target) != obj["signatures"][name]:
            keep_edited(target, name)
        else:
            remove(target)
        if os.path.lexists(folder / str(i)):
            shutil.move(folder / str(i), target)
        marker.unlink()
    for name, before in settings.items():
        path = Path(name)
        after = obj.get("after", {}).get(name)
        now = current[name]
        if not rollback and active and active != "Lagoon" and not restore_theme:
            if path.parent == CONFIG / "kdedefaults":
                continue
        if path.is_symlink():
            continue
        if rollback and read(path) == before:
            continue
        if rollback or now == after:
            write(path, before)
        elif now is not None:
            if path == PANELS and obj["layout"] and "lagoon-launcher" in now:
                write(STATE / "last-layout.conf", now)
                write(path, before)
            elif path != PANELS:
                merged = merge(before, after, now)
                if merged != now:
                    write(path, merged)
    if obj["gtk"]:
        for key, value in gsettings().items():
            prior = obj["gtk"][key]
            if prior and prior != value and (rollback or value == obj.get("gtk_after", {}).get(key)):
                subprocess.run(["gsettings", "set", SCHEMA, key, prior], check=False)
    if obj["spotify"] and (folder / "spotify-started").exists():
        selected = dict(fields(current.get(str(SPICE)))).get(("[Setting]", "current_theme"), "")
        if rollback or selected.partition("=")[2].strip() == "Teal":
            try:
                if (folder / "stock").exists():
                    spice("restore")
                else:
                    spice("apply")
            except (OSError, subprocess.CalledProcessError):
                print("Spicetify needs a manual refresh.", file=sys.stderr)
    shutil.rmtree(folder)


def uninstall():
    if PENDING.exists():
        undo(PENDING, rollback=True)
    history = versions()
    # Plasma can write its in-memory panel layout over the restored file on exit.
    # Pause only its managed shell, and only when our replacement is still in use.
    service = "plasma-plasmashell.service"
    restore_layout = (any(load(folder)["layout"] for folder in history)
                      and "lagoon-launcher" in (read(PANELS) or ""))
    restart = restore_layout and query("systemctl", "--user", "is-active", service) == "active"
    if restart:
        subprocess.run(["systemctl", "--user", "stop", service], check=True)
    try:
        for folder in history:
            undo(folder)
    finally:
        if restart:
            subprocess.run(["systemctl", "--user", "start", service], check=True)
    (STATE / "klassyrc").unlink(missing_ok=True)
    (Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "icon-cache.kcache").unlink(missing_ok=True)
    print("Lagoon removed. Sign out and back in to reload Plasma.")


if __name__ == "__main__":
    action = sys.argv[1]
    if action == "prepare":
        prepare(*sys.argv[2:])
    elif action == "spotify":
        root = spotify_path()
        stock = (root / "Apps/xpui.spa").is_file()
        spice("config", "spotify_path", str(root), "current_theme", "Teal", "color_scheme", "Teal")
        if stock:
            (PENDING / "stock").touch()
        (PENDING / "spotify-started").touch()
        spice(*(["backup", "apply"] if stock else ["apply"]))
    elif action == "check-spotify":
        print("Spotify:", spotify_path())
    elif action == "rollback":
        undo(PENDING, rollback=True)
    else:
        {"deploy": deploy, "finish": finish, "uninstall": uninstall}[action]()
