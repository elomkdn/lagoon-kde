# Lagoon

A KDE Plasma 6 theme for CachyOS in the [Catppuccin](https://catppuccin.com) Mocha
palette with the Teal accent, with a matching GTK theme. Its Plasma theme started from
[CachyOS Nord](https://github.com/CachyOS/CachyOS-Nord-KDE).

Lagoon is an independent project: it is not made by, nor endorsed by, the CachyOS or the
Catppuccin teams.

It comes with [Teal](https://github.com/elomkdn/teal-icons), an icon theme in the same
colors, and [Teal Pill](https://github.com/elomkdn/teal-pill), a music island for the top bar:
everything in one download.

![The Lagoon desktop: top bar, floating dock and wallpaper](screenshots/desktop.jpg)

- **One accent everywhere**: buttons, check boxes, selections, text fields,
  progress and busy indicators all follow the color scheme's accent.
- **GTK and GNOME apps**: the libadwaita look, like Qt apps, with the same tones and
  teal selections, libadwaita apps included. GTK 3 apps are translucent and blurred like Qt
  apps; GTK 4 and libadwaita apps, which KWin can't blur, keep a hint of translucency.
- **Layout**: a top bar and a floating dock, with System Settings, the terminal, your browser
  and your file manager, and Shelly or CachyOS's package installer where one is installed. On the left of
  the top bar, the active app's name in bold, then its menus; the window's title is in its
  tooltip. In the middle, [Teal Pill](#teal-pill), included, follows the player that is playing. Its launcher is
  [App Grid](https://appgrid.xarbit.dev) (`plasma6-applets-appgrid` in the AUR) if it is
  installed when the layout is applied, Plasma's own otherwise. Under each open app, a bar:
  long for a window on screen, short for a minimized one, teal for the active one, split in
  two for several windows. While an app copies files, a teal tile fills up behind its icon,
  from left to right. To resize the dock, keep its height even (72, 76, 80…): at an odd
  height, the split falls a pixel off center.
- **Translucent panels, popups and windows**: the top bar, the dock, popups and tooltips let
  the blurred desktop show through, with smooth rounded corners and no outline. They turn
  opaque when KWin's blur effect is off, or when a panel is set to opaque. Qt apps' windows
  (Dolphin, Kate, Ark, Okular…) and the terminal are translucent and blurred too, title bar
  included.
- **Wallpapers**: Catppuccin waves and the CachyOS logo, and the same waves without the logo,
  for the lock screen. Both in 7 resolutions.
- **Terminal**: Konsole's colors in Mocha, translucent and blurred like the windows, through a
  *Lagoon* profile; a profile you chose already stays yours, and can take the *Lagoon* color
  scheme.
- **Splash screen**: the wallpaper's logo, whose bubbles float up from the C while
  the session loads, then fades into the desktop.
- **Window decoration**: Klassy with rounded corners, selected by the installer when it is
  installed, or Catppuccin Mocha Classic with square corners (see
  [Rounded windows](#rounded-windows)).
- **Icons**: [Teal](https://github.com/elomkdn/teal-icons), included and selected by default:
  app icons in Catppuccin colors, the apps' own logos, Papirus's system icons. To
  keep yours, install with `--no-icons`. Cachy-Update's tray icon switches to its light style, which keeps
  CachyOS's logo (a style you chose stays).
- **Cursors**: Teal, included: Catppuccin Mocha Teal's cursors with a thicker outline, a
  gradient from foam to sapphire and a rounded arrow, so that they show even on the teal accent.

![Teal, the icon theme that comes with Lagoon](screenshots/teal-icons.png)

*[Teal](https://github.com/elomkdn/teal-icons), the icon theme that comes with Lagoon.*

![Teal, the cursors that come with Lagoon, on Mocha, on the teal accent and on a light background](screenshots/teal-cursors.png)

*The Teal cursors: a thick dark outline keeps them clear on the teal accent and on light pages.*

## Install

Run the installer as your regular user in a Plasma 6 terminal. Python 3 and
`flock` (util-linux) are required. Close Spotify before applying its theme.
For the full suite, keep `lagoon-kde`, `teal-icons`, `bowl` and `spicetify-teal`
side by side or use an archive built with `./dist.sh --suite`.
Teal Pill ships inside Lagoon.

```sh
./install.sh --check --suite
./install.sh --suite --apply-layout --dock=72
```

This replaces the panels. To keep yours, use `--apply` and add the widgets
manually. Sign out and back in to load the Qt and GTK modules. Restart Spotify
to see the new colors. The regular install below needs no sibling repositories.


1. Get the theme, either way:

   - **A clone of the repository**: the installer builds the theme first (under a minute),
     with Python and librsvg. It builds a local Teal checkout with Papirus when present, or downloads Teal. To
     update, `git pull` and run `./install.sh` again.

     ```sh
     git clone https://github.com/elomkdn/lagoon-kde.git
     cd lagoon-kde
     ./install.sh
     ```

   - **A release archive**: download `Lagoon.tar.gz` from the
     [releases](https://github.com/elomkdn/lagoon-kde/releases), extract it and run the
     installer in it. The theme is prebuilt and can be installed offline.

     ```sh
     tar -xzf Lagoon.tar.gz
     cd Lagoon
     ./install.sh
     ```

2. Recommended, not required: [Kvantum](https://github.com/tsujan/Kvantum)
   (`sudo pacman -S kvantum`), the style engine that gives Qt apps the theme's look;
   without it, they keep Breeze in the theme's colors.
3. In a terminal, the installer offers to apply Lagoon right away, and to replace your panels
   with its top bar and dock. Or, later, pick **Lagoon** in *System Settings → Colors &
   Themes → Global Theme*. Tick
   *Desktop and window layout* to get the top bar and dock, or add them one at a time:
   right-click the desktop, *Add Panel*, then **Lagoon Top Bar** or
   **Lagoon Dock**.
4. Recommended: rounded windows, like the rest of the theme, with
   [Klassy](#rounded-windows). Install it before Lagoon, or run the installer again after:

   ```sh
   paru -S klassy
   ./install.sh --apply
   ```

| Option | Effect |
|---|---|
| `--check` | Verify dependencies without installing. Add `--apply` to require a live Plasma session. |
| `--suite` | Enable both Bowl and Spicetify Teal. |
| `--bowl` | Install Bowl and add it to the new top bar, beside the system tray. |
| `--spotify` | Use an initialized Spicetify setup. Detect Spotify in its configured location, /opt or spotify-launcher. |
| `--compact` | Use a 30 px bar, short weekday and five columns in App Grid. |
| `--dock=64`, `--dock=72`, `--dock=80` | Pick the dock height. The default is 80 logical pixels. |
| `--klassy` | Klassy with Lagoon's configuration in place of yours, see [Rounded windows](#rounded-windows) |
| `--no-klassy` | keeps the square decoration even if Klassy is installed |
| `--firefox` | Firefox's window buttons as the theme's red, yellow and green dots (restart Firefox) |
| `--no-icons` | keeps your icon theme: Teal is neither installed nor selected |
| `--apply` | applies Lagoon at the end without asking, keeping your panels and a wallpaper you chose |
| `--apply-layout` | applies Lagoon with its top bar and dock, in place of your panels |
| `--no-apply` | installs only, without asking: your icons, colors and panels stay as they are |
| `--uninstall` | the same as `./uninstall.sh` |

The layout options affect new panels. To change them on an existing desktop,
apply the layout again or add panels from the updated templates. With `--no-apply`
only the assets are copied. Run the installer again with your selected options and
`--apply` to enable GTK, Kvantum, Spicetify and other integrations.

Choose **Lagoon OLED** in the wallpaper settings for a black center and muted
teal waves. The original Lagoon and Lagoon Waves remain available.

## Uninstall

```sh
./uninstall.sh
```

The installer saves previous assets and affected settings under
`$XDG_STATE_HOME/lagoon` (normally `~/.local/state/lagoon`). Keep this directory
until uninstall. If activation fails, the installer rolls back that attempt.
During removal, files that still match the installation revert to the saved
version. Later changes to shared configuration files are merged by key where
possible. Edited assets are kept under `recovered/`.

If Lagoon replaced your panels and its layout is still present, removal can
briefly restart Plasma Shell to restore the previous layout. A modified Lagoon
layout is saved in `last-layout.conf`. Sign out and back in after removal.
Legacy installations with only a `lagoon/kept` marker use the older cleanup
and leave independent Teal icons alone.

## Teal Pill

![Teal Pill: the pill in the top bar and its card](screenshots/teal-pill.png)

[Teal Pill](https://github.com/elomkdn/teal-pill) comes with Lagoon, in the middle of the top
bar: an island for every player that speaks MPRIS (Spotify, Elisa, Haruna, mpv, Firefox, Chromium, Brave…).

- **The pill**: the cover and bars that sway while music plays, in the cover's color; on hover,
  it widens to show the title. Middle click plays or pauses, the wheel sets the volume, the
  mouse's back and forward buttons skip.
- **The card**, on click: it comes out just under the pill, with the cover, the song, its
  progress between the times, previous, play/pause and next, a button that opens the player,
  and synced lyrics. With several players open, each one is there to pick.
- **Artist credits**: the Lagoon top bar looks up missing credits on MusicBrainz by default.
  When the player lists a single artist, Teal Pill sends the song title and artist to MusicBrainz.
  You can turn this off in the widget settings.
- **Panel lyrics** are off by default. Opening lyrics in the card or enabling panel lyrics
  looks up the song on lrclib.net.
- **What else is going on**: the charger, headphones connecting (with their battery) or the
  power profile changing widen it for a moment; colored signs show while a microphone records
  (peach), a camera is in use (green) or the screen is shared (mauve), with the app's name
  in the tooltip and the card, and when the system was started from a snapshot (yellow).

Its settings (right-click the pill, *Configure Teal Pill…*) choose the players to follow,
and these activities. It is also available on its own, for other themes.

## Rounded windows

Everything in the theme is rounded but the default window decoration: Catppuccin Mocha
Classic is an Aurorae theme, and Aurorae cannot tell KWin its corner radius (rounded
corners would leave the bottom of windows square and show the blur of translucent apps
in the corners). The global theme selects it because it needs nothing else installed.

The recommended decoration is [Klassy](https://github.com/paulmcauley/klassy), from the
AUR (`paru -S klassy`): KWin then rounds the whole window, blur included. A ready-made
Klassy configuration is included (`extras/klassy/klassyrc`): 15 px corners, matching
GTK windows and Plasma popups, the same red, yellow and green buttons (keep-above, off
until it is on, then mauve), a title bar at 80 % opacity when active and 88 % when inactive, a faint
outline, and a deeper shadow on the active window.

When Klassy is installed, the installer selects it as it applies Lagoon. A Klassy
configuration of your own is kept; to take Lagoon's instead (yours is saved in the installation journal):

```sh
./install.sh --klassy
```

The installer also adds Lagoon to Klassy's presets: after changing a setting, Klassy's
settings > Presets > Lagoon > Load brings Lagoon's configuration back.

Applying the global theme from System Settings selects the Catppuccin decoration again, since
it has to work without Klassy: `./install.sh --apply` brings the rounded windows back.

Some apps draw their own title bar instead of the decoration. Two of them can be told
to use it:

- **Telegram**: Settings > Advanced > *Use system window frame*.
- **ONLYOFFICE**: Settings on the start page > the option to use the system title bar,
  then restart ONLYOFFICE.

## License

[GPL-3.0-or-later](LICENSE). This theme builds on the work of CachyOS, Catppuccin,
Vince Liuice, GabePoel and lassekongo83: see [CREDITS.md](CREDITS.md).
