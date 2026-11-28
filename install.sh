#!/usr/bin/env bash
# Installs Lagoon for the current user (~/.local/share), from a release archive or
# from a clone of the repository (the theme is then built first, in a temporary folder).
#
# usage: ./install.sh [--klassy | --no-klassy] [--firefox] [--no-icons] [--apply | --apply-layout | --no-apply]
#   --klassy      select the Klassy window decoration (rounded corners, 15 px) right away, with
#                 Lagoon's configuration in place of yours (kept as klassyrc.bak). Without this
#                 option, Klassy is selected when Lagoon is applied, if it is installed, and a
#                 configuration of yours is kept
#   --no-klassy   keep the square Catppuccin decoration even if Klassy is installed
#   --firefox     give Firefox's window buttons the theme's red, yellow and green dots, with a
#                 userChrome.css in each Firefox profile (an existing one is kept)
#   --no-icons    keep your icon theme: Teal, the theme's icons, is neither installed nor selected
#   --apply       apply Lagoon at the end without asking, keeping your panels
#   --apply-layout  apply Lagoon with its top bar and dock, in place of your panels
#   --no-apply    install only, without asking and without changing a setting of the look;
#                 apply it later from System Settings
#   --uninstall   the same as ./uninstall.sh: remove Lagoon, Teal Pill and the Teal icons
#
# In a terminal, the installer shows each step as it runs, and asks at the end whether to apply
# Lagoon now, and whether to replace your panels with its top bar and dock.
#
# The Kvantum application style (the libadwaita look for Qt apps) is part of the theme:
# the global theme selects Kvantum, and this script selects its Lagoon theme.
# Kvantum (package 'kvantum') is recommended, not required: without it, Qt apps keep Breeze
# in the theme's colors. The GTK theme is selected too (GTK 3/4
# settings, which KDE keeps in sync, gsettings and xsettingsd): a global theme cannot do it.
# libadwaita (GNOME) apps ignore GTK themes: they get the theme's colors from one line in
# ~/.config/gtk-4.0/gtk.css.
set -euo pipefail

HERE=$(dirname "$(realpath "$0")")
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
THEME=Lagoon

klassy=auto     # auto (when Lagoon is applied, if Klassy is installed), yes, no
firefox=false
icons=true
uninstall=false
apply=ask       # ask, yes, no
layout=ask      # ask, yes, no
# Teal, the icon theme that comes with Lagoon (github.com/elomkdn/teal-icons)
for arg in "$@"; do
  case $arg in
    --gtk) ;;  # older option: the GTK theme is now always selected
    --libadwaita) ;;  # older option: libadwaita apps are now always themed
    --klassy) klassy=yes ;;
    --no-klassy) klassy=no ;;
    --firefox) firefox=true ;;
    --no-icons) icons=false ;;
    --apply) apply=yes; [ "$layout" = ask ] && layout=no ;;
    --apply-layout) apply=yes; layout=yes ;;
    --no-apply) apply=no ;;
    --uninstall) uninstall=true ;;
    --kvantum) ;;  # older option: Kvantum is now always set up
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

# --- how the steps show ---------------------------------------------------------------------
# In a terminal, a step runs in the background while a spinner turns, then shows ✓ or ✗ (with
# what went wrong); elsewhere (a script, a log), the steps just print their name.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
interactive=false
[ -t 1 ] && [ -t 0 ] && interactive=true

step() { # message, command…
  local message=$1; shift
  if ! $interactive; then
    echo "$message…"
    "$@"
    return
  fi
  "$@" > "$WORK/step.log" 2>&1 &
  local pid=$! frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏' i=0 status=0
  while kill -0 "$pid" 2>/dev/null; do
    printf '\r  \033[36m%s\033[0m %s' "${frames:i++%${#frames}:1}" "$message"
    sleep 0.08
  done
  wait "$pid" || status=$?
  if [ "$status" -eq 0 ]; then
    printf '\r  \033[32m✓\033[0m %s\n' "$message"
  else
    printf '\r  \033[31m✗\033[0m %s\n' "$message"
    cat "$WORK/step.log" >&2
    exit "$status"
  fi
}

note() { # a line under the steps
  if $interactive; then printf '    %s\n' "$*"; else echo "$*"; fi
}

ask() { # question, default (y or n) -> 0 for yes
  local answer hint="[Y/n]"
  [ "$2" = n ] && hint="[y/N]"
  printf '%s %s ' "$1" "$hint"
  read -r answer || answer=""
  case ${answer:-$2} in [YyOo]*) return 0 ;; *) return 1 ;; esac
}

$interactive && printf '\n  \033[1mLagoon\033[0m, for the KDE Plasma desktop\n\n'

# --- uninstall: uninstall.sh, next to this script --------------------------------------------

if $uninstall; then
  exec "$HERE/uninstall.sh"
fi

# --- the theme --------------------------------------------------------------------------------

# From a clone of the repository: build the theme first
SRC=$HERE/share
if [ ! -d "$SRC" ]; then
  missing=()
  command -v rsvg-convert >/dev/null || missing+=(librsvg)
  command -v python3 >/dev/null || missing+=(python)
  if [ ${#missing[@]} -gt 0 ]; then
    echo "Missing packages to build the theme: sudo pacman -S ${missing[*]}" >&2
    exit 1
  fi
  SRC=$WORK/share
  step "Building the theme (under a minute)" env DEST="$SRC" "$HERE/build.sh"
fi

# What was there before Lagoon and is not its own: uninstall.sh leaves it in place. Written once,
# at the first install; without this file (an install by an earlier version), all is removed.
KEPT=$CONFIG/lagoon/kept
flatpak_global=$DATA/flatpak/overrides/global
if [ ! -e "$KEPT" ] && [ ! -d "$DATA/plasma/look-and-feel/Lagoon" ]; then
  mkdir -p "$(dirname "$KEPT")"
  {
    [ -d "$DATA/aurorae/themes/CatppuccinMocha-Classic" ] && echo aurorae
    [ -d "$DATA/icons/catppuccin-mocha-teal-cursors" ] && echo cursors
    grep -qs '^filesystems=.*xdg-data/themes' "$flatpak_global" && echo flatpak-themes
    grep -qs '^filesystems=.*xdg-config/gtk-4.0' "$flatpak_global" && echo flatpak-gtk4
    true
  } > "$KEPT"
fi

# Copy the built files, replacing any previous version
PARTS=(
  plasma/look-and-feel/Lagoon                               # global theme (layout, splash)
  plasma/desktoptheme/Lagoon                                # Plasma theme
  icons/Teal-cursors                                        # Teal, the cursors (Catppuccin's, retouched)
  color-schemes/Lagoon.colors                               # color scheme
  aurorae/themes/CatppuccinMocha-Classic                    # window decoration
  themes/$THEME                                             # GTK theme
  wallpapers/Lagoon                                         # wallpaper
  wallpapers/Lagoon-Waves                                   # the lock screen's, without the logo
  plasma/layout-templates/com.github.elomkdn.lagoon.dock    # "Add panel" templates
  plasma/layout-templates/com.github.elomkdn.lagoon.topbar
  plasma/plasmoids/com.github.elomkdn.tealpill              # Teal Pill, the top bar's music island
  plasma/plasmoids/com.github.elomkdn.lagoon.title          # the active app's name, in the top bar
  icons/hicolor/scalable/apps/lagoon-launcher.svg           # the launcher's icon
  konsole/Lagoon.colorscheme                                # the terminal's colors
  konsole/Lagoon.profile                                    # and a profile that takes them
)
copy_parts() {
  local part
  for part in "${PARTS[@]}"; do
    rm -rf "${DATA:?}/$part"
    mkdir -p "$(dirname "$DATA/$part")"
    cp -r "$SRC/$part" "$DATA/$part"
  done
  rm -rf "${DATA:?}/wallpapers/Lagoon-Glow"  # a wallpaper of earlier versions
  # the cursor page of System Settings looks in ~/.icons, not in ~/.local/share/icons
  if [ "$DATA" = "$HOME/.local/share" ] && [ ! -e "$HOME/.icons/Teal-cursors" ]; then
    mkdir -p "$HOME/.icons"
    ln -s "$DATA/icons/Teal-cursors" "$HOME/.icons/Teal-cursors"
  fi
  # Catppuccin's cursors as they come, which earlier versions installed, unless they were there
  # before Lagoon: the retouched ones take their place
  if ! grep -qsx cursors "$KEPT"; then
    rm -rf "${DATA:?}/icons/catppuccin-mocha-teal-cursors"
    if [ -L "$HOME/.icons/catppuccin-mocha-teal-cursors" ]; then rm -f "$HOME/.icons/catppuccin-mocha-teal-cursors"; fi
    if [ "$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme 2>/dev/null)" = catppuccin-mocha-teal-cursors ]; then
      kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme Teal-cursors
    fi
  fi
}
step "Installing the theme, its wallpapers and Teal Pill" copy_parts

# --- GTK and libadwaita apps ------------------------------------------------------------------

set_ini() { # file key value
  mkdir -p "$(dirname "$1")"
  touch "$1"
  grep -q '^\[Settings\]' "$1" || printf '[Settings]\n' >> "$1"
  if grep -q "^$2=" "$1"; then sed -i "s|^$2=.*|$2=$3|" "$1"; else sed -i "/^\[Settings\]/a $2=$3" "$1"; fi
}

setup_gtk() {
  # libadwaita apps ignore the GTK theme: they read its palette from the user stylesheet,
  # through one line that imports it. KDE rewrites this file at each login to add its own
  # import, which turned the links of earlier versions (--libadwaita) into frozen copies.
  local css=$CONFIG/gtk-4.0/gtk.css palette=$DATA/themes/$THEME/gtk-4.0/lagoon.css f
  mkdir -p "$CONFIG/gtk-4.0"
  for f in gtk.css gtk-dark.css assets; do
    if [ -L "$CONFIG/gtk-4.0/$f" ] && [[ $(readlink "$CONFIG/gtk-4.0/$f") == "$DATA/themes/$THEME/"* ]]; then
      rm "$CONFIG/gtk-4.0/$f"
    fi
  done
  if [ -f "$css" ] && grep -q 'ripple-on-headerbar' "$css"; then rm "$css"; fi  # frozen copy
  touch "$css"
  { echo "@import url(\"file://${palette// /%20}\");"; grep -v "/themes/$THEME/gtk-4.0/" "$css" || true; } > "$css.new"
  mv "$css.new" "$css"

  # Flatpak apps only see the theme, and the line above, if they may read them
  if command -v flatpak >/dev/null; then
    flatpak override --user --filesystem=xdg-data/themes:ro --filesystem=xdg-config/gtk-4.0:ro
  fi

  set_ini "$CONFIG/gtk-3.0/settings.ini" gtk-theme-name "$THEME"
  set_ini "$CONFIG/gtk-4.0/settings.ini" gtk-theme-name "$THEME"
  if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface gtk-theme "$THEME" || true
    # GTK apps on Wayland read gsettings. A stuck dconf service accepts changes without saving
    # them: GTK apps then keep an old theme, font and cursor size. Restart it once if needed.
    if [ "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)" != "'$THEME'" ]; then
      pkill -x dconf-service 2>/dev/null || true
      gsettings set org.gnome.desktop.interface gtk-theme "$THEME" || true
    fi
    if [ "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)" != "'$THEME'" ]; then
      touch "$WORK/dconf-stuck"
    elif [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && command -v qdbus6 >/dev/null; then
      # let KDE copy its fonts, icons and cursor to GTK again (they may be stale after such a stall)
      qdbus6 org.kde.kded6 /kded org.kde.kded6.unloadModule gtkconfig >/dev/null 2>&1 &&
        qdbus6 org.kde.kded6 /kded org.kde.kded6.loadModule gtkconfig >/dev/null 2>&1 || true
    fi
  fi
  local x=$CONFIG/xsettingsd/xsettingsd.conf
  if [ -f "$x" ]; then
    sed -i "s|^Net/ThemeName .*|Net/ThemeName \"$THEME\"|" "$x"
    pkill -HUP xsettingsd 2>/dev/null || true
  fi

  # GTK 3 window buttons light up together through a small module, which GTK loads from this
  # variable. Plasma reads this folder when it starts: it works from the next session on.
  local module=$DATA/themes/$THEME/gtk-3.0/liblagoonbuttons.so script=$CONFIG/plasma-workspace/env/lagoon-gtk3.sh
  if [ -f "$module" ] && ! ldd "$module" 2>&1 | grep -q 'not found'; then
    mkdir -p "$(dirname "$script")"
    printf 'export GTK3_MODULES="%s${GTK3_MODULES:+:$GTK3_MODULES}"\n' "$module" > "$script"
  else
    rm -f "$script"
    touch "$WORK/no-gtk3-module"
  fi
}
step "Theming GTK and GNOME apps" setup_gtk
if [ -e "$WORK/no-gtk3-module" ]; then
  note "The window buttons of GTK 3 apps will light up one at a time: their module is missing or cannot load here."
fi
if [ -e "$WORK/dconf-stuck" ]; then
  note "dconf does not save GTK settings: log out and back in, then run this script again."
fi

# --- Kvantum ----------------------------------------------------------------------------------

setup_kvantum() {
  # the Kvantum theme ships with the GTK theme, in themes/$THEME/Kvantum, where Kvantum finds
  # it. The global theme cannot write Kvantum's own config; applying it again keeps this one.
  local kv=$CONFIG/Kvantum/kvantum.kvconfig
  if [ "$(kreadconfig6 --file "$kv" --group General --key theme 2>/dev/null)" != "$THEME" ]; then
    mkdir -p "$(dirname "$kv")"
    [ -f "$kv" ] && cp "$kv" "$kv.bak"
    kwriteconfig6 --file "$kv" --group General --key theme "$THEME"
  fi
  # before 1.2, Dolphin and the portal had a variant of their own: every app has its colors now
  kwriteconfig6 --file "$kv" --group Applications --key "$THEME-KIO" --delete 2>/dev/null || true
  rm -rf "${DATA:?}/themes/$THEME-KIO"
}
step "Setting up the Qt style (Kvantum)" setup_kvantum

setup_qt_plugin() {
  # KIO's Places panel writes its selection in light text, unreadable on the accent, unless a
  # small Qt plugin steps in. Plasma reads this folder when it starts: from the next session on.
  local dir=$DATA/themes/$THEME/qt6 script=$CONFIG/plasma-workspace/env/lagoon-qt.sh
  if [ -f "$dir/generic/liblagoonplaces.so" ] && ! ldd "$dir/generic/liblagoonplaces.so" 2>&1 | grep -q 'not found'; then
    mkdir -p "$(dirname "$script")"
    {
      printf 'export QT_PLUGIN_PATH="%s${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"\n' "$dir"
      printf 'export QT_QPA_GENERIC_PLUGINS="lagoonplaces${QT_QPA_GENERIC_PLUGINS:+,$QT_QPA_GENERIC_PLUGINS}"\n'
    } > "$script"
  else
    rm -f "$script"
  fi
}
step "Keeping the Places panel readable" setup_qt_plugin
kvantum_ok=true
if ! ls /usr/lib*/qt6/plugins/styles/libkvantum.so >/dev/null 2>&1; then
  kvantum_ok=false
  note "Kvantum is not installed: Qt apps keep Breeze, in the theme's colors (optional)."
fi

# --- Teal, the icon theme ---------------------------------------------------------------------

# the icon theme before Lagoon's, to keep it with --no-icons when the global theme is applied
previous_icons=$(kreadconfig6 --file kdeglobals --group Icons --key Theme 2>/dev/null || true)

if $icons; then
  TEAL=$HERE/teal-icons
  if [ ! -x "$TEAL/install.sh" ]; then
    # a clone of the repository: Teal's own release archive
    fetch_teal() {
      local url=https://github.com/elomkdn/teal-icons/releases/latest/download/teal-icons.tar.gz
      command -v curl >/dev/null && curl -fsSL "$url" -o "$WORK/teal.tar.gz" \
        && tar -xzf "$WORK/teal.tar.gz" -C "$WORK"
    }
    if (interactive=false; fetch_teal) 2>/dev/null; then
      TEAL=$WORK/teal-icons
      $interactive && printf '  \033[32m✓\033[0m %s\n' "Downloading the Teal icons"
    else
      TEAL=""
      note "The Teal icons could not be downloaded: Lagoon is installed without them."
      note "Run ./install.sh again when online, or use the release archive, which has them."
    fi
  fi
  if [ -n "$TEAL" ]; then
    # Teal becomes the icon theme when Lagoon is applied (the global theme selects it), not
    # before: installing alone changes nothing. Already in use, it is set again, which makes
    # the session load the new files.
    teal_set=()
    [ "$previous_icons" = Teal ] && teal_set=(--set)
    step "Installing the Teal icons (a few thousand files)" "$TEAL/install.sh" "${teal_set[@]}"
  fi
fi

# --- Klassy and Firefox -----------------------------------------------------------------------

klassy_installed() { ls /usr/lib*/qt6/plugins/org.kde.kdecoration3/org.kde.klassy.so >/dev/null 2>&1; }

# Lagoon's Klassy configuration: this one, the one Lagoon last wrote (a copy is kept in
# ~/.config/lagoon), or one an earlier Lagoon wrote (extras/klassy/earlier.sha256). A
# configuration changed since is the user's.
LAGOON_KLASSYRC=$CONFIG/lagoon/klassyrc
is_lagoon_klassyrc() {
  local rc=$1
  cmp -s "$rc" "$HERE/extras/klassy/klassyrc" && return 0
  [ -f "$LAGOON_KLASSYRC" ] && cmp -s "$rc" "$LAGOON_KLASSYRC" && return 0
  grep -qx "$(sha256sum < "$rc" | cut -d' ' -f1)" "$HERE/extras/klassy/earlier.sha256" 2>/dev/null
}

write_klassyrc() {
  local rc=$CONFIG/klassy/klassyrc
  mkdir -p "$(dirname "$rc")" "$(dirname "$LAGOON_KLASSYRC")"
  cp "$HERE/extras/klassy/klassyrc" "$rc"
  cp "$HERE/extras/klassy/klassyrc" "$LAGOON_KLASSYRC"
}

set_klassy() { # "ours": Lagoon's configuration even over one of the user's, which is kept as .bak
  local rc=$CONFIG/klassy/klassyrc
  if [ "${1:-}" = ours ] || [ ! -f "$rc" ]; then
    [ -f "$rc" ] && [ ! -f "$rc.bak" ] && ! is_lagoon_klassyrc "$rc" && cp "$rc" "$rc.bak"
    write_klassyrc
  fi
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.klassy
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Klassy
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize None
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto false
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight EHFSM
  qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || true
}
# a configuration from an earlier Lagoon, unchanged since, becomes this version's
refresh_klassy() {
  write_klassyrc
  qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || true
}
if [ "$klassy" != no ] && [ -f "$CONFIG/klassy/klassyrc" ] && is_lagoon_klassyrc "$CONFIG/klassy/klassyrc"; then
  if ! cmp -s "$CONFIG/klassy/klassyrc" "$HERE/extras/klassy/klassyrc"; then
    step "Updating Lagoon's Klassy configuration" refresh_klassy
  elif ! cmp -s "$LAGOON_KLASSYRC" "$HERE/extras/klassy/klassyrc"; then
    # already this version: its copy, to recognise it once a later Lagoon changes it
    mkdir -p "$(dirname "$LAGOON_KLASSYRC")"
    cp "$HERE/extras/klassy/klassyrc" "$LAGOON_KLASSYRC"
  fi
fi

if [ "$klassy" = yes ]; then
  if ! klassy_installed; then
    echo "Klassy is not installed: install it first (https://github.com/paulmcauley/klassy)" >&2
    exit 1
  fi
  step "Selecting Klassy, rounded windows (15 px)" set_klassy ours
fi

# Lagoon among Klassy's presets as well, to come back to it after changing a setting (Klassy's
# settings > Presets > Lagoon > Load): klassyrc's settings, in Klassy's preset file format
add_klassy_preset() {
  local preset=$WORK/Lagoon.klpw version
  # a command-line tool, but a Qt app: offscreen, it needs no screen
  version=$(QT_QPA_PLATFORM=offscreen timeout 30 klassy-settings --version | awk '{print $NF}')
  [ -n "$version" ] || return 1
  { printf '[Klassy Window Decoration Preset File]\nversion=%s\n\n[Windeco Preset Lagoon]\n' "$version"
    grep -v -e '^\[' -e '^$' "$HERE/extras/klassy/klassyrc"; } > "$preset"
  QT_QPA_PLATFORM=offscreen timeout 30 klassy-settings --import-preset "$preset"
}
# a convenience: if Klassy refuses it (another version, a crash), the install goes on
if [ "$klassy" != no ] && klassy_installed && command -v klassy-settings >/dev/null; then
  if ! (step "Adding Lagoon to Klassy's presets" add_klassy_preset); then
    note "Lagoon could not be added to Klassy's presets: the rest of the install is not affected."
  fi
fi

# Firefox draws its window buttons itself, out of reach of GTK themes: a userChrome.css gives
# them the dots (Firefox reads it once toolkit.legacyUserProfileCustomizations.stylesheets is set)
set_firefox() {
  local ini path dir chrome
  for ini in "$CONFIG/mozilla/firefox/profiles.ini" "$HOME/.mozilla/firefox/profiles.ini"; do
    [ -f "$ini" ] || continue
    while IFS= read -r path; do
      case $path in /*) dir=$path ;; *) dir=$(dirname "$ini")/$path ;; esac
      [ -d "$dir" ] || continue
      mkdir -p "$dir/chrome"
      cp "$HERE/extras/firefox/lagoon.css" "$dir/chrome/lagoon.css"
      chrome=$dir/chrome/userChrome.css
      touch "$chrome"
      if ! grep -q 'lagoon.css' "$chrome"; then
        { echo '@import url("lagoon.css");'; cat "$chrome"; } > "$chrome.new"
        mv "$chrome.new" "$chrome"
      fi
      grep -qs 'legacyUserProfileCustomizations.stylesheets' "$dir/user.js" ||
        echo 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true); // Lagoon' >> "$dir/user.js"
    done < <(sed -n 's/^Path=//p' "$ini")
  done
}
if $firefox; then
  step "Giving Firefox's window buttons the dots (restart Firefox)" set_firefox
fi

# --- apply it now? ----------------------------------------------------------------------------

in_plasma=false
[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && command -v plasma-apply-lookandfeel >/dev/null && in_plasma=true

if $in_plasma && [ "$apply" = ask ]; then
  if $interactive; then
    echo
    if ask "  Apply Lagoon now?" y; then
      apply=yes
      if [ "$layout" = ask ]; then
        ask "  Also replace your panels with Lagoon's top bar and dock?" n && layout=yes || layout=no
      fi
    else
      apply=no
    fi
    echo
  else
    apply=no
  fi
fi

set_lock_screen() {
  # behind the avatar and the password, the logo would blur into a stain; a wallpaper the user
  # chose for the lock screen stays
  local lock=(--file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General)
  [ -z "$(kreadconfig6 "${lock[@]}" --key Image 2>/dev/null)" ] || return 0
  kwriteconfig6 "${lock[@]}" --key Image "file://$DATA/wallpapers/Lagoon-Waves"
  kwriteconfig6 "${lock[@]}" --key PreviewImage "file://$DATA/wallpapers/Lagoon-Waves"
}

set_wallpaper() {
  # keeping the panels keeps the wallpaper too: Lagoon's takes the place of the system's (CachyOS
  # sets its own), never of one the user chose
  local image
  while IFS= read -r image; do
    case ${image#file://} in /usr/share/*) ;; *) return 0 ;; esac
  done < <(sed -n 's/^Image=//p' "$CONFIG/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null)
  plasma-apply-wallpaperimage "$DATA/wallpapers/Lagoon" >/dev/null 2>&1 || true
}

set_konsole() {
  # the terminal takes Lagoon's colors through its profile, unless the user has chosen one already
  [ -z "$(kreadconfig6 --file konsolerc --group "Desktop Entry" --key DefaultProfile 2>/dev/null)" ] || return 0
  kwriteconfig6 --file konsolerc --group "Desktop Entry" --key DefaultProfile Lagoon.profile
}

set_update_tray() {
  # Cachy-Update's tray icon in its default blue style has the name of its launcher, which Teal
  # draws: the tray would lose CachyOS's logo. Its light style keeps it. A style the user chose
  # stays; the comment line marks ours for uninstall.sh.
  $icons && command -v arch-update >/dev/null || return 0
  local conf=${XDG_CONFIG_HOME:-$HOME/.config}/arch-update/arch-update.conf
  local state=${XDG_STATE_HOME:-$HOME/.local/state}/arch-update/tray_icon
  grep -qsE '^[[:space:]]*TrayIconStyle[[:space:]]*=' "$conf" && return 0
  mkdir -p "$(dirname "$conf")"
  [ -f "$conf" ] || cp /usr/share/arch-update/config/arch-update.conf.example "$conf" 2>/dev/null || true
  printf '%s\n' "# Lagoon: the tray keeps CachyOS's logo, which Teal draws over in the blue style" \
    'TrayIconStyle=light' >> "$conf"
  # the running tray follows its state file
  [ -f "$state" ] && sed -i 's/-blue\(-cb\)\?$/-light\1/' "$state"
  return 0
}

apply_lagoon() {
  set_lock_screen
  set_konsole
  set_update_tray
  # from a neutral folder: given a name that is also a folder where it runs (the release
  # archive's "Lagoon", for ./Lagoon/install.sh), Plasma would take that folder for the theme
  if [ "$layout" = yes ]; then
    (cd / && plasma-apply-lookandfeel -a Lagoon --resetLayout)
  else
    (cd / && plasma-apply-lookandfeel -a Lagoon)
    set_wallpaper
  fi
  # the global theme selects Teal and the square Catppuccin decoration: keep the user's choices
  if ! $icons && [ -n "$previous_icons" ]; then
    /usr/lib/plasma-changeicons "$previous_icons" 2>/dev/null ||
      kwriteconfig6 --file kdeglobals --group Icons --key Theme "$previous_icons"
  fi
  # and rounded windows, with Klassy if it is there: the global theme cannot ask for it, since
  # it must also work without. A Klassy configuration of the user's stays (--klassy replaces it).
  if [ "$klassy" != no ] && klassy_installed; then set_klassy; fi
}

if $in_plasma && [ "$apply" = yes ]; then
  step "Applying Lagoon$([ "$layout" = yes ] && echo ", with its top bar and dock")" apply_lagoon
  cat <<EOF

Lagoon is applied. Restart the apps already open to see it everywhere.
EOF
  $kvantum_ok || echo "Optional: Kvantum (sudo pacman -S kvantum) gives Qt apps the theme's look."
else
  cat <<EOF

Lagoon is installed. To apply it:
  - System Settings > Colors & Themes > Global Theme > "Lagoon"
    (tick "Desktop and window layout" to get the top bar and floating dock,
    or add them later: right-click the desktop > Add Panel),
  - or run ./install.sh --apply again.
EOF
  $kvantum_ok || echo "  - Optional: Kvantum (sudo pacman -S kvantum) gives Qt apps the theme's look."
  if [ "$klassy" != no ] && klassy_installed; then
    echo "  - Applying the global theme from System Settings selects the square Catppuccin decoration:
    ./install.sh --apply selects Klassy and its rounded windows too."
  fi
fi
