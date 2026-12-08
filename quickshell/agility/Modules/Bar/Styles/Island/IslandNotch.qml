import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    required property Item islandContainer
    required property QtObject islandBar
    required property Item leftPill
    required property Item centerPill
    required property Item rightPill

    readonly property bool isNotchActive: SettingsService.barIslandMode && SettingsService.islandNotchMode
    visible: isNotchActive && opacity > 0.001
    opacity: isNotchActive ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }
    }

    readonly property real earSize: 8
    readonly property real halfIdleWidth: (leftPill && rightPill && islandContainer)
        ? Math.max(110, Math.max((islandContainer.width / 2) - (leftPill.x - 8), (rightPill.x + rightPill.width + 8) - (islandContainer.width / 2)))
        : 120
    readonly property real idleWidth: Math.round(halfIdleWidth * 2)
    readonly property real idleX: islandContainer ? Math.round((islandContainer.width - idleWidth) / 2) : 0
    readonly property real idleHeight: 32
    readonly property real idleRadius: 16

    readonly property string target: islandBar.activeIslandTarget
    readonly property bool isCenterOpen: target === "center" && (islandBar.isOpen || islandBar.isRemoving)
    readonly property bool isRightOpen: target === "right" && (islandBar.isOpen || islandBar.isRemoving)
    readonly property bool isLeftOpen: target === "left" && (islandBar.isOpen || islandBar.isRemoving)
    readonly property bool hasNotif: centerPill ? (centerPill.hasActiveNotifications && !centerPill.isRemovingNotif) : false

    // Reactive Notch Capsule Bounds (Un-padded by ears)
    readonly property real currentNotchX: {
        if (isCenterOpen && centerPill)
            return idleX + (centerPill.x - idleX) * centerPill.openProgress;
        if (isRightOpen && rightPill)
            return idleX + (rightPill.x - idleX) * rightPill.openProgress;
        if (isLeftOpen && leftPill)
            return idleX + (leftPill.x - idleX) * leftPill.openProgress;
        if (hasNotif && centerPill)
            return centerPill.x;
        return idleX;
    }

    readonly property real currentNotchWidth: {
        if (isCenterOpen && centerPill)
            return idleWidth + (centerPill.width - idleWidth) * centerPill.openProgress;
        if (isRightOpen && rightPill)
            return idleWidth + (rightPill.width - idleWidth) * rightPill.openProgress;
        if (isLeftOpen && leftPill)
            return idleWidth + (leftPill.width - idleWidth) * leftPill.openProgress;
        if (hasNotif && centerPill)
            return centerPill.width;
        return idleWidth;
    }

    readonly property real currentNotchHeight: {
        if (isCenterOpen && centerPill)
            return idleHeight + (centerPill.height - idleHeight) * centerPill.openProgress;
        if (isRightOpen && rightPill)
            return idleHeight + (rightPill.height - idleHeight) * rightPill.openProgress;
        if (isLeftOpen && leftPill)
            return idleHeight + (leftPill.height - idleHeight) * leftPill.openProgress;
        if (hasNotif && centerPill)
            return centerPill.height;
        return idleHeight;
    }

    readonly property real currentNotchRadius: {
        if (isCenterOpen && centerPill)
            return idleRadius + (centerPill.radius - idleRadius) * centerPill.openProgress;
        if (isRightOpen && rightPill)
            return idleRadius + (rightPill.radius - idleRadius) * rightPill.openProgress;
        if (isLeftOpen && leftPill)
            return idleRadius + (leftPill.radius - idleRadius) * leftPill.openProgress;
        if (hasNotif && centerPill)
            return centerPill.radius;
        return idleRadius;
    }

    // Outer geometry accounting for ears
    x: Math.round(currentNotchX - earSize)
    y: 0
    width: Math.round(currentNotchWidth + earSize * 2)
    height: Math.round(currentNotchHeight)
    z: 0

    property color notchColor: Theme.barResolvedBg
    property color borderColor: Theme.barResolvedBorder

    function getNotchPath(totalW, totalH, nw, nh, br, e) {
        if (totalW <= 0 || totalH <= 0 || nw <= 0 || nh <= 0)
            return "";

        let r = Math.max(0, Math.min(br, Math.min(nw / 2, nh)));
        let ear = Math.max(0, Math.min(e, Math.min(nw / 4, nh / 2)));
        let leftX = ear;
        let rightX = ear + nw;

        // Path starting at outer top-left ear tip
        let p = `M 0 0 `;
        // 1. Concave top-left ear curving into (leftX, ear)
        p += `C ${ear * 0.45} 0, ${leftX} ${ear * 0.55}, ${leftX} ${ear} `;
        // 2. Left vertical edge down to corner
        if (nh - r > ear)
            p += `L ${leftX} ${nh - r} `;
        // 3. Convex bottom-left rounded corner
        p += `C ${leftX} ${nh - r * 0.45}, ${leftX + r * 0.45} ${nh}, ${leftX + r} ${nh} `;
        // 4. Bottom horizontal edge
        p += `L ${rightX - r} ${nh} `;
        // 5. Convex bottom-right rounded corner
        p += `C ${rightX - r * 0.45} ${nh}, ${rightX} ${nh - r * 0.45}, ${rightX} ${nh - r} `;
        // 6. Right vertical edge up to ear
        if (nh - r > ear)
            p += `L ${rightX} ${ear} `;
        // 7. Concave top-right ear curving out to (rightX + ear, 0)
        p += `C ${rightX} ${ear * 0.55}, ${rightX + ear * 0.55} 0, ${rightX + ear} 0 `;
        // 8. Close along top edge back to origin
        p += `Z`;
        return p;
    }

    LinearGradient {
        id: notchGradientDef
        x1: 0; y1: 0; x2: 0; y2: Math.max(1, root.height)
        GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.barBgAlpha * 0.95) }
        GradientStop { position: 1.0; color: Qt.rgba(Theme.bgSecondary.r, Theme.bgSecondary.g, Theme.bgSecondary.b, Theme.barBgAlpha * 0.7) }
    }

    Shape {
        id: shapeItem

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: true
        layer.smooth: true
        layer.samples: 4

        ShapePath {
            strokeWidth: 1
            strokeColor: root.borderColor
            fillColor: SettingsService.barGlassMode === "gradient" ? "transparent" : root.notchColor
            fillGradient: SettingsService.barGlassMode === "gradient" ? notchGradientDef : null

            PathSvg {
                path: root.getNotchPath(root.width, root.height, root.currentNotchWidth, root.currentNotchHeight, root.currentNotchRadius, root.earSize)
            }
        }

        // Specular highlight along the notch ears in Liquid Glass mode
        ShapePath {
            strokeWidth: Theme.isLiquidGlass ? 1.5 : 0
            strokeColor: Theme.isLiquidGlass ? Theme.liquidGlassEffectiveGloss : "transparent"
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathSvg {
                path: Theme.isLiquidGlass ? (
                    `M 0 1 C ${root.earSize * 0.45} 1, ${root.earSize} ${root.earSize * 0.55 + 1}, ${root.earSize} ${root.earSize + 1} ` +
                    `M ${root.width - root.earSize} ${root.earSize + 1} C ${root.width - root.earSize} ${root.earSize * 0.55 + 1}, ${root.width - root.earSize * 0.45} 1, ${root.width} 1`
                ) : ""
            }
        }

        layer.effect: MultiEffect {
            shadowEnabled: HyprlandService.hyprShadow && !DisplayProfileService.gameModeActive && (SystemInfoService.powerProfile !== "power-saver")
            shadowColor: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, Theme.isDark ? 0.85 : 0.35)
            shadowBlur: 0.6
            shadowVerticalOffset: 2
            blurMax: HyprlandService.hyprShadowRange
        }
    }
}
