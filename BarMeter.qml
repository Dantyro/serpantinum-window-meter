import QtQuick
import qs.sdk

BarFace {
    id: root

    tooltip: "Window Meter · click to toggle"
    onClicked: plugin.exec(["python3", plugin.path + "/monitor.py"], function(exitCode, stdout, stderr) {
        if (exitCode !== 0) plugin.log.error("Could not start Window Meter: " + stderr);
    })

    PluginIcon {
        text: "󰍛"
        font.pixelSize: root.s(15)
    }
}
