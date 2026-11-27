import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: Qt.locale().name.startsWith("zh") ? "常规" : "General"
        icon: "preferences-system"
        source: "Settings.qml"
    }
    ConfigCategory {
        name: Qt.locale().name.startsWith("zh") ? "API 服务商" : "API Providers"
        icon: "network-server"
        source: "ProviderSettingsPage.qml"
    }
}
