// Lagoon dock: a floating, translucent dock at the bottom, fitted to its icons, that steps aside
// when a window covers it.
var panel = new Panel
panel.location = "bottom"
// 80 px: 64 px icons (Plasma rounds them down to 48, 64…) once the panel and task
// margins are taken off, with room around them
panel.height = 80
panel.alignment = "center"
panel.lengthMode = "fit"
panel.hiding = "dodgewindows"
panel.floating = true
panel.opacity = "translucent"

// the launchers: System Settings, a package manager (Shelly, else CachyOS's package installer,
// where one is installed), the terminal, the browser and the file manager
var launchers = ["applications:systemsettings.desktop"]
if (applicationExists("com.shellyorg.shelly.desktop")) {
    launchers.push("applications:com.shellyorg.shelly.desktop")
} else if (applicationExists("cachyos-pi.desktop")) {
    launchers.push("applications:cachyos-pi.desktop")
}
launchers.push("applications:org.kde.konsole.desktop", "preferred://browser", "preferred://filemanager")

var tasks = panel.addWidget("org.kde.plasma.icontasks")
tasks.currentConfigGroup = ["General"]
tasks.writeConfig("launchers", launchers.join(","))
