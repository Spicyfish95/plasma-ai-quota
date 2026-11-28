pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import org.kde.ksvg as KSvg

KSvg.FrameSvgItem {
    id: glass

    property Item wallpaper: null
    property real strength: 1
    property real backdropOpacity: 1

    imagePath: "widgets/panel-background"
    prefix: ["south", ""]
    opacity: strength

    function scenePosition(item) {
        let x = 0;
        let y = 0;
        for (; item; item = item.parent) {
            x += item.x;
            y += item.y;
        }
        return Qt.point(x, y);
    }

    Loader {
        anchors.fill: parent
        z: -1
        active: glass.visible && glass.strength > 0 && glass.backdropOpacity > 0
            && width > 0 && height > 0 && glass.wallpaper !== null && glass.Window.window
            && glass.wallpaper.Window.window === glass.Window.window
            && glass.GraphicsInfo.api !== GraphicsInfo.Software

        sourceComponent: MultiEffect {
            id: backdrop

            opacity: glass.backdropOpacity
            source: sample
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 40
            maskEnabled: true
            maskSource: frameMask
            maskThresholdMin: 0.12
            maskSpreadAtMin: 0.1

            ShaderEffectSource {
                id: sample
                anchors.fill: parent
                visible: false
                sourceItem: glass.wallpaper
                sourceRect: {
                    const target = glass.scenePosition(glass);
                    const wallpaper = glass.scenePosition(sourceItem);
                    return Qt.rect(target.x - wallpaper.x, target.y - wallpaper.y, width, height);
                }
                textureSize: Qt.size(Math.ceil(width / 2), Math.ceil(height / 2))
            }

            KSvg.FrameSvgItem {
                id: frameMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                imagePath: glass.imagePath
                prefix: glass.usedPrefix ? ["mask-" + glass.usedPrefix, glass.usedPrefix] : ["mask", ""]
            }
        }
    }
}
