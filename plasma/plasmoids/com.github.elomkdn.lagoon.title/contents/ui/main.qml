// Lagoon Title: the name of the active app, in bold, before the global menu. Its window's
// title is in the tooltip. With no active window (the desktop), it takes no room.
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    property string appName: ""
    property string windowTitle: ""
    // an app without a name (no desktop file) shows its window's title instead
    readonly property string shown: appName !== "" ? appName : windowTitle

    preferredRepresentation: fullRepresentation
    Plasmoid.status: shown !== "" ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus

    // Keep the full name discoverable even when the panel is short of room.
    toolTipMainText: windowTitle || shown
    toolTipSubText: ""

    // every window, on every desktop and screen: only the active one matters
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
    }

    function refresh() {
        const index = tasks.activeTask;
        if (!index || index.row < 0) {  // no active window: the desktop has the focus
            appName = "";
            windowTitle = "";
            return;
        }
        appName = tasks.data(index, TaskManager.AbstractTasksModel.AppName) || "";
        windowTitle = tasks.data(index, Qt.DisplayRole) || "";
    }

    Connections {
        target: tasks
        function onActiveTaskChanged() { root.refresh(); }
        // a window renamed, or an app that sets its name late
        function onDataChanged() { root.refresh(); }
        function onCountChanged() { root.refresh(); }
    }

    Component.onCompleted: refresh()

    fullRepresentation: Item {
        readonly property real padding: Kirigami.Units.smallSpacing * 2
        // Use logical pixels on the panel's screen, including scaled laptop displays.
        readonly property real limit: Screen.width > 0
            ? Math.min(Kirigami.Units.gridUnit * 14, Math.round(Screen.width * 0.13))
            : Kirigami.Units.gridUnit * 14
        // The panel rounds the width it keeps: leave a pixel so a name that fits is
        // never elided for the lack of a fraction of one.
        readonly property real contentWidth: Math.min(Math.ceil(label.implicitWidth) + 1, limit)
        readonly property real wanted: root.shown !== ""
            ? contentWidth + Math.ceil(padding * 2) : 0

        Layout.preferredWidth: wanted
        Layout.minimumWidth: Math.min(wanted, Kirigami.Units.gridUnit * 4)
        Layout.maximumWidth: wanted
        Layout.fillHeight: true

        PlasmaComponents.Label {
            id: label
            anchors.fill: parent
            anchors.leftMargin: parent.padding
            anchors.rightMargin: parent.padding
            visible: root.shown !== ""
            text: root.shown
            textFormat: Text.PlainText
            font.weight: Font.Bold
            elide: Text.ElideRight
            maximumLineCount: 1
            verticalAlignment: Text.AlignVCenter
        }
    }
}
