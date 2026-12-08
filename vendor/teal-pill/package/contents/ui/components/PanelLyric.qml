import QtQuick
import org.kde.plasma.components as PlasmaComponents3

Item {
    id: lyric

    required property string text
    required property var cues
    required property font font
    required property bool playing
    required property real position
    required property real start
    required property real end

    implicitHeight: label.implicitHeight
    clip: true

    readonly property real lineDuration: end > start ? end - start : Math.max(2, text.length / 12)
    property real elapsed: 0
    readonly property real progress: Math.min(1, Math.max(0, elapsed / lineDuration))
    readonly property int litLength: {
        if (!cues.length) {
            // With only line timestamps, estimate the current word from its
            // position in the text. Keep whole words together as they light up.
            const index = Math.floor(progress * text.length);
            const boundary = text.slice(index).search(/\s/);
            return boundary < 0 ? text.length : index + boundary;
        }
        for (const cue of cues) {
            if (elapsed < cue.offset) {
                return cue.index;
            }
        }
        return text.length;
    }

    // Let the render clock carry the line between position reports. Only resync for
    // a new line, a seek, or a playback state change.
    function sync() {
        motion.stop();
        elapsed = Math.max(0, Math.min(lineDuration, position - start));
        if (visible && playing && text && elapsed < lineDuration) {
            motion.from = elapsed;
            motion.to = lineDuration;
            motion.duration = Math.max(1, Math.round((lineDuration - elapsed) * 1000));
            motion.start();
        }
    }

    onPositionChanged: {
        if (visible && Math.abs(Math.max(0, Math.min(lineDuration, position - start)) - elapsed) > 0.4) {
            sync();
        }
    }
    onStartChanged: Qt.callLater(sync)
    onLineDurationChanged: Qt.callLater(sync)
    onVisibleChanged: Qt.callLater(sync)
    onPlayingChanged: Qt.callLater(sync)
    Component.onCompleted: sync()

    NumberAnimation { id: motion; target: lyric; property: "elapsed"; easing.type: Easing.Linear }

    function escaped(fragment) {
        return fragment.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    PlasmaComponents3.Label {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        readonly property real overflow: Math.max(0, implicitWidth - lyric.width)
        x: overflow ? -overflow * (effectiveHorizontalAlignment === Text.AlignRight ? 1 - lyric.progress : lyric.progress)
                    : (lyric.width - implicitWidth) / 2
        font: lyric.font
        textFormat: Text.StyledText
        text: {
            const sung = lyric.escaped(lyric.text.slice(0, lyric.litLength));
            const upcoming = lyric.escaped(lyric.text.slice(lyric.litLength));
            return sung + '<font color="#969fb9">' + upcoming + '</font>';
        }
        layer.enabled: overflow > 0
        layer.smooth: true
    }
}
