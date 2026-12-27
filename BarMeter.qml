import QtQuick
import qs.sdk

BarFace {
    id: root

    tooltip: plugin.t("barTooltip", "Window Meter · click to toggle")
    onClicked: plugin.windows.toggle("meter")

    PluginIcon {
        text: "󰖯"
        font.pixelSize: root.s(15)
    }
}
