import QtQuick
import QtQuick.Layouts
import qs.sdk

SettingsPage {
    PluginText {
        Layout.fillWidth: true
        text: "Click the Window Meter icon in Settings → Bar → General to open or close the meter."
        wrapMode: Text.WordWrap
    }
    PluginText {
        Layout.fillWidth: true
        text: "Global shortcuts are configured in Hyprland, not in plugin settings. The README has setup commands for Bash, Zsh, sh and Fish."
        wrapMode: Text.WordWrap
        color: plugin.theme.subtext
    }
}
