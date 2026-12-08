import QtQuick
import "../code/lyrics.js" as LyricsSource

QtObject {
    id: lyrics

    property string artist
    property string title
    property real seconds
    property real position
    property bool active
    readonly property string trackKey: active && title ? JSON.stringify([artist, title, Math.round(seconds)]) : ""
    property var lines: []
    property bool synced: false
    property string state_: "idle"
    property int retries: 0
    property int generation: 0

    readonly property int current: {
        if (!synced) {
            return -1;
        }
        let index = -1;
        for (let i = 0; i < lines.length && lines[i].time <= position; i++) {
            index = i;
        }
        return index;
    }

    readonly property string currentLine: current >= 0 ? lines[current].text : ""

    onTrackKeyChanged: {
        generation++;
        retry.stop();
        retries = 0;
        lines = [];
        synced = false;
        state_ = trackKey ? "loading" : "idle";
        if (trackKey) {
            Qt.callLater(load);
        }
    }

    function load() {
        if (!trackKey) {
            return;
        }
        const request = generation;
        state_ = "loading";
        LyricsSource.fetch(artist, title, seconds, result => {
            if (generation !== request) {
                return;
            }
            if (result.error && retries < 3) {
                retries++;
                retry.interval = retries * 4000;
                retry.restart();
                return;
            }
            lines = result.synced || result.plain || [];
            synced = !!result.synced;
            state_ = lines.length ? "ready" : result.error ? "error" : "none";
        });
    }

    readonly property Timer retry: Timer { onTriggered: lyrics.load() }
}
