import QtQuick
import QtQuick.Window
import Quickshell
import qs.sdk

PluginWindow {
    id: root

    implicitWidth: Screen.width
    implicitHeight: Screen.height
    anchors { top: true; left: true }
    margins { top: 0; left: 0 }
    keyboardFocus: false
    layer: "overlay"
    mask: Region { item: panel }

    property real zoom: Number(plugin.setting("zoom", 1.0))
    property real panelX: Number(plugin.setting("panelX", plugin.s(22)))
    property real panelY: Number(plugin.setting("panelY", plugin.s(38)))
    property var reading: ({})
    property var previousProcesses: ({})
    property real previousAt: 0
    property int previousPid: 0
    property bool sampleBusy: false
    property bool helperFailureNotified: false

    function t(key, fallback) { return plugin.t(key, fallback); }

    function saveGeometry() {
        plugin.setSetting("zoom", root.zoom);
        plugin.setSetting("panelX", root.panelX);
        plugin.setSetting("panelY", root.panelY);
    }

    function collectSample() {
        if (sampleBusy) return;
        sampleBusy = true;
        plugin.exec(["python3", plugin.path + "/monitor.py", "sample"], function(exitCode, stdout, stderr) {
            root.sampleBusy = false;
            if (exitCode !== 0) {
                root.reading = { error: true };
                if (!root.helperFailureNotified) {
                    plugin.notify(root.t("helperError", "Could not run the Python monitor helper."));
                    root.helperFailureNotified = true;
                }
                return;
            }
            root.helperFailureNotified = false;
            try {
                var next = JSON.parse(String(stdout));
                var now = Date.now() / 1000;
                var sameWindow = root.previousPid === next.pid;
                var elapsed = sameWindow ? now - root.previousAt : 0;
                var ticks = 0;
                var current = ({});
                for (var i = 0; i < next.processes.length; ++i) {
                    var process = next.processes[i];
                    current[String(process.pid)] = process;
                    var previous = root.previousProcesses[String(process.pid)];
                    if (sameWindow && previous && previous.start === process.start)
                        ticks += Math.max(0, process.ticks - previous.ticks);
                }
                var cpu = elapsed > 0 ? ticks / next.ticksPerSecond / elapsed * 100 : null;
                root.previousProcesses = current;
                root.previousAt = now;
                root.previousPid = next.pid;
                var memory = 0;
                for (var j = 0; j < next.processes.length; ++j)
                    memory += next.processes[j].rss;
                root.reading = {
                    name: next.name,
                    cpu: cpu === null ? null : Math.round(cpu * 10) / 10,
                    ram: Math.round(memory / 1048576),
                    processes: next.processes.length
                };
                if (cpu !== null)
                    root.history = root.history.concat([cpu]).slice(-30);
            } catch (e) {
                root.reading = { error: true };
                plugin.log.error("Could not read Window Meter sample: " + e);
            }
        });
    }

    property var history: []

    Component.onCompleted: collectSample()
    Component.onDestruction: sampleTimer.stop()

    Timer {
        id: sampleTimer
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.collectSample()
    }

    Item {
        id: panel
        x: root.panelX
        y: root.panelY
        width: plugin.s(340)
        height: plugin.s(226)
        scale: root.zoom
        transformOrigin: Item.TopLeft

        PluginCard {
            anchors.fill: parent
            baseColor: Qt.alpha(plugin.theme.base, plugin.theme.elementOpacity)
            border.width: 1
            border.color: plugin.theme.surface1
        }

        Column {
            anchors.fill: parent
            anchors.margins: plugin.s(14)
            spacing: plugin.s(7)

            Item {
                id: header
                width: parent.width
                height: plugin.s(27)

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    anchors.rightMargin: plugin.s(32)
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real grabX
                    property real grabY
                    onPressed: function(mouse) {
                        grabX = mouse.x;
                        grabY = mouse.y;
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return;
                        var panelWidth = panel.width * root.zoom;
                        var panelHeight = panel.height * root.zoom;
                        root.panelX = Math.max(plugin.s(8), Math.min(Screen.width - panelWidth - plugin.s(8),
                            root.panelX + mouse.x - grabX));
                        root.panelY = Math.max(plugin.s(8), Math.min(Screen.height - panelHeight - plugin.s(8),
                            root.panelY + mouse.y - grabY));
                    }
                    onReleased: root.saveGeometry()
                }

                PluginText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰖯  " + root.t("title", "Window Meter")
                    font.pixelSize: plugin.s(16)
                    font.bold: true
                }

                PluginText {
                    id: closeButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: plugin.s(28)
                    text: "×"
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: plugin.s(21)
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: plugin.exec(["serpantinum", "plugin", "window", "dantyro.window-meter", "meter", "close"], function(exitCode, stdout, stderr) {
                            if (exitCode !== 0) plugin.log.error("Could not close Window Meter: " + stderr);
                        })
                    }
                }
            }

            PluginText {
                width: parent.width
                text: root.reading.error ? root.t("unavailable", "Window unavailable") :
                      (root.reading.name || root.t("loading", "Measuring…"))
                font.pixelSize: plugin.s(13)
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Row {
                id: metrics
                width: parent.width
                spacing: plugin.s(8)
                Repeater {
                    model: [
                        { label: root.t("cpu", "CPU"), value: root.reading.cpu === undefined || root.reading.cpu === null ? "—" : root.reading.cpu + "%" },
                        { label: root.t("ram", "RAM"), value: root.reading.ram === undefined ? "—" : root.reading.ram + " MiB" },
                        { label: root.t("processes", "Processes"), value: root.reading.processes === undefined ? "—" : root.reading.processes }
                    ]
                    delegate: Column {
                        id: metric
                        required property var modelData
                        width: (metrics.width - 2 * metrics.spacing) / 3
                        spacing: plugin.s(2)
                        PluginText {
                            width: parent.width
                            text: metric.modelData.label
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: plugin.s(10)
                        }
                        PluginText {
                            width: parent.width
                            text: metric.modelData.value
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: plugin.s(14)
                            font.bold: true
                        }
                    }
                }
            }

            Item {
                id: chart
                width: parent.width
                height: plugin.s(43)
                readonly property real scaleMax: {
                    var peak = 100;
                    for (var i = 0; i < root.history.length; ++i) peak = Math.max(peak, root.history[i]);
                    return Math.ceil(peak / 50) * 50;
                }
                Row {
                    anchors.fill: parent
                    spacing: plugin.s(2)
                    Repeater {
                        model: 30
                        Rectangle {
                            required property int index
                            property int slot: index - (30 - root.history.length)
                            width: (chart.width - 29 * parent.spacing) / 30
                            height: slot < 0 ? 1 : Math.max(2, chart.height * root.history[slot] / chart.scaleMax)
                            anchors.bottom: parent.bottom
                            radius: plugin.s(2)
                            color: plugin.theme.mauve
                        }
                    }
                }
            }
        }

        Rectangle {
            id: grip
            z: 2
            width: plugin.s(32)
            height: plugin.s(32)
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            color: "transparent"
            PluginIcon {
                anchors.centerIn: parent
                text: "󰁌"
                color: plugin.theme.subtext0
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
                onReleased: root.saveGeometry()
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: resizeMouse.pressed
            color: "transparent"
            radius: plugin.theme.borderRadius
            border.width: 2
            border.color: plugin.theme.mauve
        }
    }
}
