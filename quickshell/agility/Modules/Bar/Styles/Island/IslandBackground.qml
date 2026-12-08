import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool enableShadow: true
    property bool enableBackground: true
    property real radius: height / 2
    default property alias content: contentSlot.data

    ThemedShadow {
        anchors.fill: shape
        radius: shape.radius
        active: root.enableBackground && root.enableShadow && !DisplayProfileService.gameModeActive && (SystemInfoService.powerProfile !== "power-saver")
        visible: active && HyprlandService.hyprShadow && opacity > 0.001
    }

    Rectangle {
        id: shape

        anchors.fill: parent
        radius: root.radius
        visible: root.enableBackground
        color: Theme.barResolvedBg
        border.color: Theme.barResolvedBorder
        border.width: 1
        antialiasing: true
        layer.enabled: true
        layer.smooth: true
        layer.samples: 4

        gradient: SettingsService.barGlassMode === "gradient" ? gradientDef : null

        Gradient {
            id: gradientDef
            GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.barBgAlpha * 0.95) }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.bgSecondary.r, Theme.bgSecondary.g, Theme.bgSecondary.b, Theme.barBgAlpha * 0.7) }
        }

        Behavior on color {
            ColorAnimation {
                duration: Constants.animNormal
            }
        }
    }

    // Top glossy specular highlight in Liquid Glass mode
    Rectangle {
        id: glassGlossHighlight
        anchors.top: shape.top
        anchors.left: shape.left
        anchors.right: shape.right
        anchors.margins: 1
        height: Math.max(1.5, Math.min(12, shape.height * 0.35))
        radius: Math.max(0, shape.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.liquidGlassEffectiveGloss }
            GradientStop { position: 0.4; color: Qt.rgba(Theme.liquidGlassEffectiveGloss.r, Theme.liquidGlassEffectiveGloss.g, Theme.liquidGlassEffectiveGloss.b, Theme.liquidGlassEffectiveGloss.a * 0.35) }
            GradientStop { position: 1.0; color: "transparent" }
        }
        visible: root.enableBackground && Theme.isLiquidGlass
        clip: true
    }

    Item {
        id: contentSlot

        anchors.fill: parent
    }

}
