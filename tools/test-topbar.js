const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const pillId = "com.github.elomkdn.tealpill";
const layout = fs.readFileSync(path.join(__dirname,
    "../plasma/layout-templates/com.github.elomkdn.lagoon.topbar/contents/layout.js"), "utf8");

for (const hasPill of [true, false]) {
    for (const hasSpotify of [true, false]) {
        const pills = [];
        let tray;
        class Panel {
            addWidget(type) {
                const widget = {
                    settings: {},
                    writeConfig(key, value) {
                        this.settings[[...this.currentConfigGroup, key].join("/")] = value;
                    }
                };
                if (type === "org.kde.plasma.systemtray") tray = widget;
                if (type === pillId) {
                    pills.push(widget);
                }
                return widget;
            }
        }
        vm.runInNewContext(layout, {
            Panel,
            knownWidgetTypes: hasPill ? [pillId] : [],
            applicationExists: name => name === "spotify.desktop" && hasSpotify
        });
        assert.equal(tray.settings["General/hiddenItems"], hasPill ? "org.kde.plasma.mediacontroller" : undefined);
        assert.equal(pills.length, hasPill ? 1 : 0);
        if (hasPill) {
            const settings = pills[0].settings;
            assert.equal(settings["General/lookupArtistCredits"], true);
            assert.equal(settings["General/players"] ?? "", "");
            assert.equal(settings["General/showPanelLyrics"] ?? false, false);
        }
    }
}
