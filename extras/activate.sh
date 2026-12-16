#!/usr/bin/env bash
# Sourced by install.sh after the assets have been built and settings saved.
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
  local css=$CONFIG/gtk-4.0/gtk.css palette=$DATA/themes/$THEME/gtk-4.0/lagoon.css
  mkdir -p "$CONFIG/gtk-4.0"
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
    pkill -u "$UID" -HUP -x xsettingsd 2>/dev/null || true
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
    kwriteconfig6 --file "$kv" --group General --key theme "$THEME"
  fi
  # before 1.2, Dolphin and the portal had a variant of their own: every app has its colors now
  kwriteconfig6 --file "$kv" --group Applications --key "$THEME-KIO" --delete 2>/dev/null || true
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
if ! ls /usr/lib*/qt6/plugins/styles/libkvantum.so >/dev/null 2>&1; then
  note "Kvantum is not installed: Qt apps keep Breeze, in the theme's colors (optional)."
fi

# --- Klassy and Firefox -----------------------------------------------------------------------

klassy_installed() { ls /usr/lib*/qt6/plugins/org.kde.kdecoration3/org.kde.klassy.so >/dev/null 2>&1; }

# Lagoon's Klassy configuration: this one, the one Lagoon last wrote (a copy is kept in
# ~/.config/lagoon), or one an earlier Lagoon wrote (extras/klassy/earlier.sha256). A
# configuration changed since is the user's.
LAGOON_KLASSYRC=$STATE/klassyrc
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

set_klassy() { # "ours": Lagoon's configuration even over one of the user's, which the journal preserves
  local rc=$CONFIG/klassy/klassyrc
  if [ "${1:-}" = ours ] || [ ! -f "$rc" ]; then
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

set_onlyoffice() {
  # ONLYOFFICE draws its own title bar unless its QSettings file asks for the system one.
  command -v onlyoffice-desktopeditors >/dev/null || [ -f "$CONFIG/onlyoffice/DesktopEditors.conf" ] || return 0
  local conf=$CONFIG/onlyoffice/DesktopEditors.conf
  mkdir -p "$(dirname "$conf")"
  touch "$conf"
  if grep -q '^titlebar=' "$conf"; then
    sed -i 's/^titlebar=.*/titlebar=system/' "$conf"
  elif grep -q '^\[General\]$' "$conf"; then
    sed -i '/^\[General\]$/a titlebar=system' "$conf"
  else
    printf '[General]\ntitlebar=system\n' >> "$conf"
  fi
}

apply_lagoon() {
  set_lock_screen
  set_konsole
  set_update_tray
  set_onlyoffice
  # from a neutral folder: given a name that is also a folder where it runs (the release
  # archive's "Lagoon", for ./Lagoon/install.sh), Plasma would take that folder for the theme
  if [ "$layout" = yes ]; then
    (cd / && plasma-apply-lookandfeel -a Lagoon --resetLayout)
  else
    (cd / && plasma-apply-lookandfeel -a Lagoon)
    set_wallpaper
  fi
  if $icons; then
    kwriteconfig6 --file systemsettingsrc --group Icons --key Theme Teal-Settings
    kwriteconfig6 --file plasmashellrc --group Icons --key Theme Teal-Shell
  fi
  # and rounded windows, with Klassy if it is there: the global theme cannot ask for it, since
  # it must also work without. A Klassy configuration of the user's stays (--klassy replaces it).
  if [ "$klassy" != no ] && klassy_installed; then set_klassy; fi
}


step "Applying Lagoon" apply_lagoon
if $spotify; then
  step "Applying Teal to Spotify" python3 -I "$HERE/extras/state.py" spotify
fi
