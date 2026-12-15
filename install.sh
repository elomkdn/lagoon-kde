#!/usr/bin/env bash
set -euo pipefail
HERE=$(dirname "$(realpath "$0")")
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
STATE=${XDG_STATE_HOME:-$HOME/.local/state}/lagoon
THEME=Lagoon
apply=ask layout=no klassy=auto dock=80
icons=true compact=false bowl=false spotify=false firefox=false check=false
for arg in "$@"; do
  case "$arg" in
    --apply) apply=yes; layout=no ;;
    --apply-layout) apply=yes; layout=yes ;;
    --no-apply) apply=no; layout=no ;;
    --suite) bowl=true; spotify=true ;;
    --bowl) bowl=true ;;
    --spotify) spotify=true ;;
    --no-icons) icons=false ;;
    --no-klassy) klassy=no ;;
    --klassy) klassy=yes ;;
    --firefox) firefox=true ;;
    --compact) compact=true ;;
    --dock=64|--dock=72|--dock=80) dock=${arg#*=} ;;
    --check) check=true ;;
    --uninstall) exec "$HERE/uninstall.sh" ;;
    --gtk|--libadwaita|--kvantum) ;;
    --help|-h)
      cat <<'HELP'
./install.sh [--check] [--suite | --bowl | --spotify] [--compact] [--dock=64|72|80]
             [--no-icons] [--klassy | --no-klassy] [--firefox]
             [--apply | --apply-layout | --no-apply]
  --check         Check dependencies without installing anything
  --suite         Add Bowl and Spicetify Teal
  --apply         Keep the current panels
  --apply-layout  Replace the current panels with the Lagoon bar and dock
  --no-apply      Copy assets only, without changing desktop settings
  --compact       Short date, 30 px bar and a smaller launcher menu
  --uninstall     Restore the previous settings and remove managed files
HELP
      exit 0 ;;
    *) echo "Unknown option: $arg (see --help)" >&2; exit 2 ;;
  esac
done
fail() { echo "$*" >&2; exit 1; }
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

for tool in python3 flock; do
  command -v "$tool" >/dev/null || fail "Missing $tool"
done
state() { python3 -I "$HERE/extras/state.py" "$@"; }
in_plasma=false
if [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]] && command -v plasma-apply-lookandfeel >/dev/null &&
   qdbus6 2>/dev/null | grep -E '^[[:space:]]*org\.kde\.plasmashell[[:space:]]*$' >/dev/null; then
  in_plasma=true
fi
TEAL=$HERE/teal-icons
if [[ ! -x $TEAL/install.sh && -x $HERE/../teal-icons/install.sh ]]; then TEAL=$HERE/../teal-icons; fi
BOWL=$HERE/../bowl
SPOTIFY=$HERE/../spicetify-teal
if [[ -d $HERE/bowl ]]; then BOWL=$HERE/bowl; fi
if [[ -d $HERE/spicetify-teal ]]; then SPOTIFY=$HERE/spicetify-teal; fi
if [[ ! -d $HERE/share ]]; then
  command -v rsvg-convert >/dev/null || fail "Install librsvg first."
fi
if $icons; then
  if [[ -x $TEAL/install.sh && ! -d $TEAL/share/icons/Teal && ! -f /usr/share/icons/Papirus-Dark/index.theme ]]; then
    fail "Install papirus-icon-theme to build the local icons, or use --no-icons."
  fi
  if [[ ! -x $TEAL/install.sh ]]; then
    command -v curl >/dev/null || fail "Install curl or use --no-icons."
    echo "Teal icons will be downloaded from the release page."
  fi
fi
if $bowl; then
  [[ -f $BOWL/package/metadata.json ]] || fail "Missing ../bowl"
fi
if $spotify; then
  [[ -f $SPOTIFY/user.css && -f $SPOTIFY/color.ini ]] || fail "Missing ../spicetify-teal"
fi
if [[ $apply = ask ]]; then
  apply=no
  if $interactive && $in_plasma && ! $check && ask "Apply Lagoon now?" y; then
    apply=yes
    if ask "Replace the current panels with Lagoon's bar and dock?" n; then layout=yes; fi
  fi
fi
if [[ $apply = yes ]]; then
  for tool in kwriteconfig6 kreadconfig6 qdbus6; do command -v "$tool" >/dev/null || fail "Missing $tool"; done
  if [[ $klassy = yes ]]; then
    ls /usr/lib*/qt6/plugins/org.kde.kdecoration3/org.kde.klassy.so >/dev/null 2>&1 || fail "Klassy is missing."
  fi
  $in_plasma || fail "Open a terminal in Plasma to apply, or use --no-apply."
fi
if $spotify && { $check || [[ $apply = yes ]]; }; then state check-spotify; fi
echo "Lagoon · Teal icons: $icons · Bowl: $bowl · Spotify: $spotify · dock: $dock px"
if $check; then
  echo "Live Plasma session: $in_plasma"
  if ls /usr/lib*/qt6/plugins/styles/libkvantum.so >/dev/null 2>&1; then echo "Qt: Kvantum available"; else echo "Qt: Breeze fallback"; fi
  if ls /usr/lib*/qt6/plugins/org.kde.kdecoration3/org.kde.klassy.so >/dev/null 2>&1; then echo "Klassy available"; else echo "Decoration: Aurorae fallback"; fi
  echo "Preflight complete. No files installed."
  exit 0
fi

WORK=$(mktemp -d)
pending=false
cleanup() {
  local rc=$?
  if $pending; then
    echo "Installation interrupted. Restoring the previous state." >&2
    state rollback || echo "Check $STATE before retrying." >&2
  fi
  rm -rf "$WORK"
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT TERM
SRC=$WORK/share
if [[ -d $HERE/share ]]; then
  cp -a "$HERE/share" "$SRC"
else
  step "Building Lagoon" env DEST="$SRC" "$HERE/build.sh"
fi
PARTS=(
  plasma/look-and-feel/Lagoon                               # global theme (layout, splash)
  plasma/desktoptheme/Lagoon                                # Plasma theme
  icons/Teal-cursors                                        # Teal, the cursors (Catppuccin's, retouched)
  color-schemes/Lagoon.colors                               # color scheme
  aurorae/themes/CatppuccinMocha-Classic                    # window decoration
  themes/$THEME                                             # GTK theme
  wallpapers/Lagoon                                         # wallpaper
  wallpapers/Lagoon-OLED
  wallpapers/Lagoon-Waves                                   # the lock screen's, without the logo
  plasma/layout-templates/com.github.elomkdn.lagoon.dock    # "Add panel" templates
  plasma/layout-templates/com.github.elomkdn.lagoon.topbar
  plasma/plasmoids/com.github.elomkdn.tealpill              # Teal Pill, the top bar's music island
  plasma/plasmoids/com.github.elomkdn.lagoon.title          # the active app's name, in the top bar
  icons/hicolor/scalable/apps/lagoon-launcher.svg           # the launcher's icon
  konsole/Lagoon.colorscheme                                # the terminal's colors
  konsole/Lagoon.profile                                    # and a profile that takes them
)
# Stage all optional components before making any change to the user's desktop.
if $icons; then
  if [[ ! -x $TEAL/install.sh ]]; then
    curl -fsSL --retry 2 https://github.com/elomkdn/teal-icons/releases/latest/download/teal-icons.tar.gz -o "$WORK/icons.tar.gz"
    tar -xzf "$WORK/icons.tar.gz" -C "$WORK"
    TEAL=$WORK/teal-icons
  fi
  mkdir -p "$WORK/home/.local/share"
  if [[ -d $DATA/applications ]]; then
    ln -s "$DATA/applications" "$WORK/home/.local/share/applications"
  fi
  step "Preparing Teal" env HOME="$WORK/home" XDG_DATA_HOME="$SRC" XDG_CONFIG_HOME="$WORK/config" \
    XDG_CACHE_HOME="$WORK/cache" "$TEAL/install.sh"
  for name in Teal Teal-Papirus Teal-Shell Teal-Settings; do
    if [[ -d $SRC/icons/$name ]]; then PARTS+=("icons/$name"); fi
  done
  if [[ $apply = yes ]]; then
    for file in "$SRC"/applications/*.desktop; do
      if [[ -f $file && ! -e $DATA/applications/${file##*/} && ! -L $DATA/applications/${file##*/} ]]; then PARTS+=("applications/${file##*/}"); fi
    done
  fi
else
  sed -i '/^\[kdeglobals\]\[Icons\]$/,+1d' "$SRC/plasma/look-and-feel/Lagoon/contents/defaults"
fi
if $bowl; then
  id=com.github.elomkdn.bowl
  widget=plasma/plasmoids/$id
  cp -a "$BOWL/package" "$SRC/$widget"
  cp "$BOWL/package/contents/icons/$id.svg" "$SRC/icons/hicolor/scalable/apps/"
  if command -v msgfmt >/dev/null; then
    locale=$SRC/$widget/contents/locale/fr/LC_MESSAGES
    mkdir -p "$locale"
    msgfmt -o "$locale/plasma_applet_$id.mo" "$BOWL/po/fr.po"
  fi
  PARTS+=("$widget" "icons/hicolor/scalable/apps/$id.svg")
fi
if $spotify; then
  mkdir -p "$WORK/Teal"
  cp "$SPOTIFY"/{user.css,color.ini} "$WORK/Teal/"
fi
# Rebuild the global layout from the same templates as "Add Panel".
templates=$SRC/plasma/layout-templates/com.github.elomkdn.lagoon
top=$templates.topbar/contents/layout.js
bottom=$templates.dock/contents/layout.js
sed -i "s/^panel.height = 80$/panel.height = $dock/" "$bottom"
if $compact; then
  sed -i 's/^panel.height = 34$/panel.height = 30/;s/dddd dd MMM/ddd d MMM/;s/"gridColumns", 6/"gridColumns", 5/' "$top"
fi
if $bowl; then
  sed -i '/^var tray =/i if (has("com.github.elomkdn.bowl")) panel.addWidget("com.github.elomkdn.bowl");' "$top"
fi
{
  for template in "$top" "$bottom"; do
    echo '(function () {'
    cat "$template"
    echo '})();'
  done
} > "$SRC/plasma/look-and-feel/Lagoon/contents/layouts/org.kde.plasma.desktop-layout.js"

mkdir -p -m 700 "$STATE"
exec 9<"$STATE"
flock -n 9 || fail "Another installation is running."
state prepare "$WORK" "$apply" "$layout" "$spotify" "$firefox" "${PARTS[@]}"
pending=true
step "Installing assets" state deploy
if [[ $apply = yes ]]; then
  rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/icon-cache.kcache"
  source "$HERE/extras/activate.sh"
fi
state finish
pending=false
if [[ $apply = yes ]]; then
  $spotify && echo "Restart Spotify to pick up Teal."
  echo "Lagoon applied. Sign out and back in to load the GTK and Qt modules."
else
  echo "Assets installed. Run ./install.sh --apply with your chosen options to activate."
fi
echo "Restore with $HERE/uninstall.sh"
