import QtQuick
import Quickshell
import qs.sdk

PluginWindow {
    id: root

    anchors { top: true; right: true; bottom: true; left: true }
    margins { top: 0; right: 0; bottom: 0; left: 0 }
    keyboardFocus: false
    layer: "overlay"
    mask: Region {
        x: panel.x
        y: panel.y
        width: panel.width * root.zoom
        height: panel.height * root.zoom
    }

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

    function formatMemory(mib) {
        if (mib === undefined || mib === null) return "—";
        if (mib < 1000) return mib + " MiB";
        var gb = Math.round(mib / 100) / 10;
        return (gb % 1 === 0 ? gb.toFixed(0) : gb.toFixed(1)) + " GB";
    }

    function saveGeometry() {
        plugin.setSetting("zoom", root.zoom);
        plugin.setSetting("panelX", root.panelX);
        plugin.setSetting("panelY", root.panelY);
    }

    function collectSample() {
        if (sampleBusy) return;
        sampleBusy = true;
        var started = plugin.exec(["python3", plugin.path + "/monitor.py", "sample"], function(exitCode, stdout, stderr) {
            root.sampleBusy = false;
            if (exitCode !== 0) {
                root.reading = { helperError: true };
                if (!root.helperFailureNotified) {
                    plugin.notify(root.t("helperError", "Could not run the Python monitor helper."));
                    root.helperFailureNotified = true;
                }
                return;
            }
            root.helperFailureNotified = false;
            try {
                var next = JSON.parse(String(stdout));
                if (next.noWindow) {
                    root.reading = { noWindow: true };
                    root.previousProcesses = ({});
                    root.previousAt = 0;
                    root.previousPid = 0;
                    root.history = [];
                    return;
                }
                var now = Date.now() / 1000;
                var sameWindow = root.previousPid === next.pid;
                if (!sameWindow) root.history = [];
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
                root.reading = { helperError: true };
                plugin.log.error("Could not read Window Meter sample: " + e);
            }
        });
        if (started === false) {
            root.sampleBusy = false;
            root.reading = { permissionError: true };
            root.previousProcesses = ({});
            root.previousAt = 0;
            root.previousPid = 0;
            root.history = [];
            if (!root.helperFailureNotified) {
                plugin.notify(root.t("permissionError", "Allow running programs"));
                root.helperFailureNotified = true;
            }
        }
    }

    property var history: []

    Component.onCompleted: collectSample()
    Component.onDestruction: sampleTimer.stop()

    Timer {
        id: sampleTimer
        interval: 750
        repeat: true
        running: true
        onTriggered: root.collectSample()
    }

    Item {
        id: panel
        x: Math.max(plugin.s(8), Math.min(root.width - width * scale - plugin.s(8), root.panelX))
        y: Math.max(plugin.s(8), Math.min(root.height - height * scale - plugin.s(8), root.panelY))
        width: plugin.s(340)
        height: plugin.s(226)
        scale: root.zoom
        transformOrigin: Item.TopLeft

        PluginCard {
            anchors.fill: parent
            baseColor: plugin.theme.base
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
                        root.panelX = panel.x;
                        root.panelY = panel.y;
                        grabX = mouse.x;
                        grabY = mouse.y;
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return;
                        var panelWidth = panel.width * root.zoom;
                        var panelHeight = panel.height * root.zoom;
                        root.panelX = Math.max(plugin.s(8), Math.min(root.width - panelWidth - plugin.s(8),
                            root.panelX + mouse.x - grabX));
                        root.panelY = Math.max(plugin.s(8), Math.min(root.height - panelHeight - plugin.s(8),
                            root.panelY + mouse.y - grabY));
                    }
                    onReleased: root.saveGeometry()
                }

                PluginIcon {
                    id: titleIcon
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰖯"
                    color: plugin.theme.text
                    font.pixelSize: plugin.s(17)
                }

                PluginText {
                    anchors.left: titleIcon.right
                    anchors.leftMargin: plugin.s(7)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.t("title", "Window Meter")
                    font.pixelSize: plugin.s(16)
                    font.bold: true
                }

                PluginIconButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    size: plugin.s(28)
                    iconFontSize: plugin.s(15)
                    icon: "󰅖"
                    onClicked: root.close()
                }
            }

            PluginText {
                id: windowName
                width: parent.width
                height: plugin.s(18)
                text: root.reading.permissionError ? root.t("permissionError", "Allow running programs") :
                      (root.reading.helperError ? root.t("unavailable", "Window unavailable") :
                      (root.reading.noWindow ? root.t("noWindow", "No focused window") :
                      (root.reading.name || root.t("loading", "Measuring…"))))
                font.pixelSize: plugin.s(13)
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Row {
                id: metrics
                width: parent.width
                spacing: plugin.s(8)
                Column {
                    width: (metrics.width - 2 * metrics.spacing) / 3
                    spacing: plugin.s(2)
                    PluginText {
                        width: parent.width
                        text: root.t("cpu", "CPU")
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: plugin.s(10)
                    }
                    PluginText {
                        width: parent.width
                        text: root.reading.cpu === undefined || root.reading.cpu === null ? "—" : root.reading.cpu + "%"
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: plugin.s(14)
                        font.bold: true
                    }
                }
                Column {
                    width: (metrics.width - 2 * metrics.spacing) / 3
                    spacing: plugin.s(2)
                    PluginText {
                        width: parent.width
                        text: root.t("ram", "RAM")
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: plugin.s(10)
                    }
                    PluginText {
                        width: parent.width
                        text: root.formatMemory(root.reading.ram)
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: plugin.s(14)
                        font.bold: true
                    }
                }
                Column {
                    width: (metrics.width - 2 * metrics.spacing) / 3
                    spacing: plugin.s(2)
                    PluginText {
                        width: parent.width
                        text: root.t("processes", "Processes")
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: plugin.s(10)
                    }
                    PluginText {
                        width: parent.width
                        text: root.reading.processes === undefined ? "—" : root.reading.processes
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: plugin.s(14)
                        font.bold: true
                    }
                }
            }

            Item {
                id: chart
                width: parent.width - grip.width - plugin.s(4)
                height: Math.max(plugin.s(43), parent.height - header.height - windowName.height - metrics.height - 3 * parent.spacing)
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
                            Behavior on height {
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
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

    }
}
