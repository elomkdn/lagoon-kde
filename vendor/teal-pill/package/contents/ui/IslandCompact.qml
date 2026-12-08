import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "components"
import "code/catppuccin.js" as Catppuccin
import "code/numbers.js" as Numbers

// In the panel, an island: a pill in Mocha's darkest color (crust). It holds the music (the
// cover and the dancing bars, the title on hover or always); the charger, headphones or a power
// profile take it for a moment; small colored signs tell a microphone, a camera, a shared screen
// or a snapshot.
// Click: the card; middle click: play/pause; wheel: volume.
MouseArea {
    id: island

    // whatever the panel's colors: the text stays readable on the crust
    Kirigami.Theme.inherit: false
    Kirigami.Theme.textColor: Catppuccin.TEXT

    readonly property bool hasMedia: root.hasMedia
    readonly property bool flashing: activities.flashing
    // nearly the panel's height, whatever it is: a thin bar must not make a tiny pill
    readonly property real pillHeight: Math.max(Kirigami.Units.iconSizes.small + 6, height - 4)
    readonly property real coverSize: pillHeight - 6
    readonly property string panelLine: root.panelLyricsEnabled ? trackLyrics.currentLine : ""
    readonly property bool showingLyrics: root.panelLyricsEnabled && trackLyrics.synced
    readonly property bool open: hasMedia && !flashing && (showingLyrics || containsMouse || Plasmoid.configuration.alwaysShowTitle)
    // A 32 px panel is the reference size for the standard Plasma font.
    readonly property real textScale: (pillHeight + 4) / 32
    readonly property real titleLimit: Kirigami.Units.gridUnit * 12 * Math.max(1, textScale)
    readonly property real titleRoom: open ? (showingLyrics ? titleLimit : Math.min(title.implicitWidth, titleLimit)) : 0
    readonly property bool hasSigns: activities.inUse.length > 0 || activities.snapshot
    readonly property bool showPill: hasMedia || flashing || hasSigns || root.cardOpen || Plasmoid.configuration.showWhenNoMedia

    Component.onCompleted: {
        root.pillItem = pill;
        root.pillCoverItem = pillCover;
    }

    Layout.preferredWidth: (showPill ? pill.width : 0) + Kirigami.Units.smallSpacing * 2
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton

    onClicked: mouse => {
        switch (mouse.button) {
        case Qt.MiddleButton: player.playPause(); break;
        case Qt.BackButton: player.previous(); break;
        case Qt.ForwardButton: player.next(); break;
        default: root.toggleCard();
        }
    }
    onWheel: wheel => player.changeVolume(wheel.angleDelta.y / 120 * 0.05, true)

    // Plasma's "no animations" setting
    readonly property bool animated: Kirigami.Units.longDuration > 0

    Rectangle {
        id: pill
        anchors.centerIn: parent
        visible: island.showPill
        height: island.pillHeight
        // never narrower than it is tall: a lone icon or sign gets a round pill, its room to
        // spare on the left
        readonly property real wanted: (island.flashing ? flash.implicitWidth : music.implicitWidth) + 16
        readonly property real spare: Math.max(0, height - wanted)
        width: wanted + spare
        radius: height / 2
        color: Catppuccin.CRUST
        clip: true
        // it gives way as the card leaves, and takes the card back with a small bump
        scale: 1 - 0.05 * root.cardProgress

        // a spring keeps its speed when the mouse comes back halfway
        Behavior on width {
            enabled: island.animated
            SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.25 }
        }

        // the music, or the microphone alone
        RowLayout {
            id: music
            anchors.left: parent.left
            anchors.leftMargin: 3 + pill.spare
            anchors.verticalCenter: parent.verticalCenter
            spacing: Kirigami.Units.smallSpacing * 2
            opacity: island.flashing ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

            // the cover; while it is away in the card, a chevron that folds the card back
            Item {
                id: pillCover
                Layout.preferredWidth: island.coverSize
                Layout.preferredHeight: island.coverSize
                visible: island.hasMedia

                Cover {
                    anchors.fill: parent
                    visible: root.cardProgress <= 0.02
                    source: player.artUrl
                    accent: root.accent
                    radius: height / 2
                }

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, root.pillHovered ? 0.16 : 0.07)
                    opacity: chevron.opacity
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                }

                Kirigami.Icon {
                    id: chevron
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.7)
                    height: width
                    scale: 0.6 + 0.4 * opacity
                    opacity: Numbers.clamp((root.cardProgress - 0.45) / 0.55)
                    // not every icon theme has the first name of each pair
                    readonly property var names: {
                        switch (Plasmoid.location) {
                        case PlasmaCore.Types.BottomEdge: return ["arrow-down", "go-down-symbolic"];
                        case PlasmaCore.Types.LeftEdge: return ["arrow-left", "go-previous-symbolic"];
                        case PlasmaCore.Types.RightEdge: return ["arrow-right", "go-next-symbolic"];
                        default: return ["arrow-up", "go-up-symbolic"];
                        }
                    }
                    source: names[0]
                    fallback: names[1]
                    isMask: true
                    color: Kirigami.Theme.textColor
                }
            }

            Item {
                Layout.preferredWidth: island.coverSize
                Layout.preferredHeight: island.coverSize
                visible: !island.hasMedia && !island.hasSigns

                Kirigami.Icon {
                    anchors.centerIn: parent
                    // the row sits 5px left of the pill's center (3px margin on the left, 13px of
                    // padding on the right): move the lone icon back
                    anchors.horizontalCenterOffset: 5
                    width: Math.round(parent.width * 0.7)
                    height: width
                    source: "view-media-track"
                    fallback: "audio-x-generic"
                }
            }

            Marquee {
                id: title
                Layout.preferredWidth: island.titleRoom
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * island.textScale
                font.bold: true
                horizontalAlignment: overflows ? Text.AlignLeft : Text.AlignHCenter
                visible: island.titleRoom > 1 && !island.panelLine
                opacity: island.open ? 1 : 0
                readonly property var credit: artistCredits.display
                text: credit.text
                scrolling: visible && (island.containsMouse || credit.multiple)
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
            }

            PanelLyric {
                Layout.preferredWidth: island.titleLimit
                visible: island.open && island.panelLine.length > 0
                text: island.panelLine
                cues: trackLyrics.lines[trackLyrics.current]?.cues ?? []
                font: title.font
                playing: root.playing
                position: trackLyrics.position
                start: trackLyrics.lines[trackLyrics.current]?.time ?? 0
                end: trackLyrics.lines[trackLyrics.current + 1]?.time ?? trackLyrics.seconds
            }

            PlayingBars {
                Layout.preferredWidth: Math.round(island.coverSize * 0.85)
                Layout.preferredHeight: Math.round(island.coverSize * 0.7)
                Layout.rightMargin: island.hasSigns ? 0 : 2
                visible: island.hasMedia
                color: root.accent
                running: root.playing
                opacity: root.playing ? 1 : 0.45
            }

            // a microphone, a camera, a shared screen
            Repeater {
                model: activities.inUse

                Sign {
                    required property var modelData
                    Layout.rightMargin: 2
                    source: modelData.icon
                    color: modelData.color
                }
            }

            // the system's own state, apart from who is using what
            Sign {
                visible: activities.snapshot
                Layout.rightMargin: 2
                source: Qt.resolvedUrl("../icons/snapshot.svg")
                color: Catppuccin.MOCHA.yellow
            }
        }

        // a passing event: its icon, its level, its value
        RowLayout {
            id: flash
            // the event on show: it stays while the pill fades it out, and the next one in
            // line takes its place through a quick fade
            property var event: null
            readonly property var coming: activities.flash
            property real swap: 1
            onComingChanged: {
                if (coming === null) {
                    return;
                }
                if (event === null || !island.animated || opacity === 0) {
                    swapping.stop();
                    event = coming;
                    swap = 1;
                } else {
                    swapping.restart();
                }
            }
            SequentialAnimation {
                id: swapping
                NumberAnimation { target: flash; property: "swap"; to: 0; duration: Kirigami.Units.shortDuration }
                ScriptAction { script: flash.event = flash.coming ?? flash.event }
                NumberAnimation { target: flash; property: "swap"; to: 1; duration: Kirigami.Units.shortDuration }
            }
            readonly property color tint: event?.kind === "charging" ? Catppuccin.MOCHA.green : Kirigami.Theme.highlightColor
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: Kirigami.Units.smallSpacing * 2
            opacity: island.flashing ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: flash.event?.icon ?? ""
                opacity: flash.swap
                isMask: true
                color: flash.event?.kind === "charging" ? flash.tint : Kirigami.Theme.textColor
                Kirigami.Theme.inherit: false
                Kirigami.Theme.textColor: flash.event?.kind === "charging" ? flash.tint : island.Kirigami.Theme.textColor
            }

            Rectangle {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                Layout.preferredHeight: 5
                visible: (flash.event?.level ?? -1) >= 0
                opacity: flash.swap
                radius: 2.5
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)

                Rectangle {
                    width: parent.width * Math.max(0, flash.event?.level ?? 0)
                    height: parent.height
                    radius: parent.radius
                    color: flash.tint
                    Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                }
            }

            PlasmaComponents3.Label {
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2
                text: flash.event?.text ?? ""
                opacity: flash.swap
                font.features: { "tnum": 1 }
                horizontalAlignment: Text.AlignRight
                color: flash.event?.kind === "charging" ? flash.tint : Kirigami.Theme.textColor
            }
        }
    }
}
