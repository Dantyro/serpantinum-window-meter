import QtQuick
import QtCore
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.sdk

PluginWindow {
    id: root
    implicitWidth: Screen.width
    implicitHeight: Screen.height
    anchors { top: true; left: true }
    margins { top: 0; left: 0 }
    property real zoom: 1.0
    property int panelX: plugin.s(22)
    property int panelY: plugin.s(38)
    Settings {
        category: "DantyroWindowMeter"
        property alias zoom: root.zoom
        property alias panelX: root.panelX
        property alias panelY: root.panelY
    }
    keyboardFocus: false
    layer: "overlay"

    property var reading: ({})
    property var history: []
    function updateReading() {
        try {
            var next = JSON.parse(String(stateFile.text()));
            reading = next;
            if (next.cpu !== undefined) history = history.concat([next.cpu]).slice(-30);
        } catch (e) {}
    }
    function t(key, fallback) { return plugin.t(key, fallback); }
    FileView {
        id: stateFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/dantyro-window-meter.json"
        watchChanges: true
        blockWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.updateReading()
    }
    Rectangle {
        x: root.panelX
        y: root.panelY
        width: plugin.s(340)
        height: plugin.s(220)
        transformOrigin: Item.TopLeft
        scale: root.zoom
        radius: plugin.s(14)
        color: Qt.rgba(plugin.theme.surface0.r, plugin.theme.surface0.g, plugin.theme.surface0.b, 0.35)
        border.color: Qt.rgba(plugin.theme.mauve.r, plugin.theme.mauve.g, plugin.theme.mauve.b, 0.45)
        border.width: 1
        Column {
            anchors.fill: parent
            anchors.margins: plugin.s(14)
            spacing: plugin.s(7)
            Text {
                text: "󰍛  Window Meter"
                color: plugin.theme.mauve
                font.pixelSize: plugin.s(19)
                font.bold: true
            }
            Text {
                width: parent.width
                text: root.reading.error ? root.t("unavailable", "Window unavailable") :
                      (root.reading.name || root.t("loading", "Measuring…"))
                color: plugin.theme.text
                font.pixelSize: plugin.s(14)
                elide: Text.ElideRight
            }
            Row {
                id: metrics
                width: parent.width
                spacing: plugin.s(8)
                Repeater {
                    model: [
                        {label: root.t("cpu", "CPU"), value: root.reading.cpu === undefined ? "—" : root.reading.cpu + "%"},
                        {label: "RAM", value: root.reading.ram === undefined ? "—" : root.reading.ram + " MiB"},
                        {label: root.t("processes", "Processes"), value: root.reading.processes === undefined ? "—" : root.reading.processes}
                    ]
                    Rectangle {
                        id: metric
                        required property var modelData
                        width: (metrics.width - 2 * metrics.spacing) / 3
                        height: plugin.s(49)
                        radius: plugin.s(8)
                        color: "transparent"
                        Column {
                            anchors.centerIn: parent
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: metric.modelData.label
                                color: plugin.theme.text
                                font.pixelSize: plugin.s(10)
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: metric.modelData.value
                                color: plugin.theme.text
                                font.pixelSize: plugin.s(14)
                                font.bold: true
                            }
                        }
                    }
                }
            }
            Item {
                width: parent.width
                height: plugin.s(38)
                Row {
                    id: chart
                    anchors.fill: parent
                    spacing: plugin.s(2)
                    Repeater {
                        model: 30
                        Rectangle {
                            required property int index
                            property int slot: index - (30 - root.history.length)
                            width: (chart.width - 29 * chart.spacing) / 30
                            height: slot < 0 ? 1 : Math.max(2, chart.height * Math.min(100, root.history[slot]) / 100)
                            anchors.bottom: parent.bottom
                            radius: 2
                            color: plugin.theme.mauve
                        }
                    }
                }
            }
            Text {
                text: root.t("hint", "Super + I to close")
                color: plugin.theme.text
                font.pixelSize: plugin.s(10)
            }
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            anchors.rightMargin: plugin.s(22)
            anchors.bottomMargin: plugin.s(22)
            z: 10
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real grabX
            property real grabY
            onPressed: function(mouse) {
                grabX = mouse.x;
                grabY = mouse.y;
            }
            onPositionChanged: function(mouse) {
                if (!pressed) return;
                var panelWidth = plugin.s(340) * root.zoom;
                var panelHeight = plugin.s(220) * root.zoom;
                root.panelX = Math.max(plugin.s(8), Math.min(Screen.width - panelWidth - plugin.s(8),
                    root.panelX + mouse.x - grabX));
                root.panelY = Math.max(plugin.s(48), Math.min(Screen.height - panelHeight - plugin.s(8),
                    root.panelY + mouse.y - grabY));
            }
        }
        Rectangle {
            id: grip
            z: 11
            width: plugin.s(34)
            height: plugin.s(34)
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            color: "transparent"
            Text {
                anchors.centerIn: parent
                text: "◢"
                color: plugin.theme.mauve
                font.pixelSize: plugin.s(13)
            }
            MouseArea {
                id: resizeMouse
                anchors.fill: parent
                cursorShape: Qt.SizeFDiagCursor
                property real startX
                property real startZoom
                onPressed: function(mouse) {
                    startX = mapToItem(null, mouse.x, mouse.y).x;
                    startZoom = root.zoom;
                }
                onPositionChanged: function(mouse) {
                    if (!pressed) return;
                    var dx = mapToItem(null, mouse.x, mouse.y).x - startX;
                    root.zoom = Math.max(0.7, Math.min(1.6, startZoom + dx / plugin.s(340)));
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: resizeMouse.pressed
            color: "transparent"
            radius: parent.radius
            border.width: 2
            border.color: plugin.theme.mauve
        }
    }


}
