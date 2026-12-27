import QtQuick
import qs.sdk

BarFace {
    id: root

    tooltip: plugin.t("barTooltip", "Window Meter · click to toggle")
    onClicked: plugin.exec(["python3", plugin.path + "/monitor.py", "toggle"], function(exitCode, stdout, stderr) {
        if (exitCode !== 0) plugin.notify(plugin.t("helperError", "Could not run the Python monitor helper."));
    })

    PluginIcon {
        text: "󰖯"
        font.pixelSize: root.s(15)
    }
}
