import QtQuick
import "../code/credits.js" as Credits

QtObject {
    id: credits

    required property string title
    required property string artists
    required property real seconds
    required property bool enabled
    readonly property var local: Credits.panelCredit(title, artists)
    readonly property string key: enabled && !local.multiple && local.track && local.artists && seconds > 0
        ? JSON.stringify([local.track, local.artists, Math.round(seconds)]) : ""
    readonly property var display: resultKey && resultKey === key ? Credits.panelCredit(title, resultArtists) : local

    property string resultKey
    property string resultArtists
    property int attempts: 0
    property var pending: null
    readonly property Timer timer: Timer { onTriggered: credits.lookup() }

    onKeyChanged: {
        timer.stop();
        if (pending) {
            pending.abort();
            pending = null;
        }
        attempts = 0;
        if (key) {
            timer.interval = 1200;
            timer.restart();
        }
    }

    function lookup() {
        const trackKey = key;
        if (!trackKey) {
            return;
        }
        if (Credits.cache.has(trackKey)) {
            resultArtists = Credits.cache.get(trackKey);
            resultKey = trackKey;
            return;
        }
        const request = new XMLHttpRequest();
        pending = request;
        attempts++;
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || key !== trackKey || pending !== request) {
                return;
            }
            pending = null;
            if (request.status !== 200) {
                if (attempts < 3) {
                    timer.interval = attempts * 5000;
                    timer.restart();
                }
                return;
            }
            try {
                const recordings = JSON.parse(request.responseText).recordings;
                resultArtists = Credits.matchArtists(recordings, local.track, local.artists, seconds);
                resultKey = trackKey;
                Credits.cache.set(trackKey, resultArtists);
                if (Credits.cache.size > 256) {
                    Credits.cache.delete(Credits.cache.keys().next().value);
                }
            } catch (error) {
                return;
            }
        };
        const quote = value => '"' + value.replace(/["\\]/g, '\\$&') + '"';
        const query = "recording:" + quote(local.track) + " AND artist:" + quote(local.artists);
        request.open("GET", "https://musicbrainz.org/ws/2/recording/?fmt=json&limit=25&query=" + encodeURIComponent(query));
        request.setRequestHeader("User-Agent", "TealPill/1.0 (https://github.com/elomkdn/teal-pill)");
        request.send();
    }
}
